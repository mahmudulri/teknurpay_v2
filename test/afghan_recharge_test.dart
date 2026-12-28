import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart' show GetStorage;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teknurpay/controllers/custom_history_controller.dart';
import 'package:teknurpay/controllers/custom_recharge_controller.dart';
import 'package:teknurpay/global_controller/languages_controller.dart';
import 'package:teknurpay/models/custom_history_model.dart';
import 'package:teknurpay/services/afghan_recharge_submission.dart';

class MemoryStorage extends Fake implements GetStorage {
  final values = <String, dynamic>{};
  bool failWrites = false;
  @override
  T? read<T>(String key) => values[key] as T?;
  @override
  Future<void> write(String key, dynamic value) async {
    if (failWrites) throw StateError('Storage unavailable');
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async => values.remove(key);
}

class TestLanguages extends Fake implements LanguagesController {
  @override
  String tr(String key) => key;
}

CustomHistoryModel history(List<int> ids) => CustomHistoryModel(
  success: true,
  data: Data(orders: ids.map((id) => Order(id: id)).toList()),
);

CustomRechargeController controller({
  required MemoryStorage storage,
  required MockClient client,
  CustomHistoryController? orders,
  Duration timeout = const Duration(seconds: 30),
}) => CustomRechargeController(
  translations: TestLanguages(),
  history:
      orders ?? CustomHistoryController(fetchPage: (_) async => history([])),
  storage: storage,
  client: client,
  accountId: () => '123',
  requestTimeout: timeout,
)..numberController.text = '0701234567';

void main() {
  test('minimum 30 AFN rejects invalid and non-finite amounts', () {
    for (final value in ['', 'abc', '-30', '0', '29.99', 'NaN', 'Infinity']) {
      expect(AfghanRechargeSubmission.validAmount(value), isFalse);
    }
    for (final value in ['30', '30.00', ' 31.5 ']) {
      expect(AfghanRechargeSubmission.validAmount(value), isTrue);
    }
  });

  test('server answers settle the outcome; only silence is unknown', () {
    RechargeSubmissionResult classify(String body, int status) =>
        AfghanRechargeSubmission.classify(http.Response(body, status));
    expect(classify('{"success":true}', 201), RechargeSubmissionResult.accepted);
    for (final status in [400, 401, 403, 404, 409, 422, 429]) {
      expect(
        classify('{"message":"Invalid"}', status),
        RechargeSubmissionResult.rejected,
      );
    }
    expect(classify('{"success":false}', 200), RechargeSubmissionResult.rejected);
    expect(classify('{"success":false}', 500), RechargeSubmissionResult.rejected);
    expect(classify('{}', 200), RechargeSubmissionResult.unknown);
    expect(
      classify('{"message":"Server Error"}', 500),
      RechargeSubmissionResult.unknown,
    );
    expect(
      classify('<html>bad gateway</html>', 502),
      RechargeSubmissionResult.unknown,
    );
    expect(
      AfghanRechargeSubmission.serverMessage(
        http.Response('{"success":false,"message":"Low balance"}', 400),
      ),
      'Low balance',
    );
    expect(
      AfghanRechargeSubmission.serverMessage(
        http.Response('{"errors":{"amount":["Too small"]}}', 422),
      ),
      'Too small',
    );
  });

  test('history replaces page one and ignores a stale response', () async {
    final stale = Completer<CustomHistoryModel>();
    var calls = 0;
    final orders = CustomHistoryController(
      fetchPage: (_) {
        return ++calls == 1 ? stale.future : Future.value(history([2]));
      },
    );
    orders.finalList.add(Order(id: 1));
    final first = orders.fetchHistory();
    await orders.fetchHistory(reset: true);
    stale.complete(history([1]));
    await first;
    expect(orders.finalList.map((order) => order.id), [2]);
    expect(orders.isLoading.value, isFalse);
  });

  test('failed history refresh preserves orders and resets loading', () async {
    final orders = CustomHistoryController(
      fetchPage: (_) async => throw Exception('offline'),
    );
    orders.finalList.add(Order(id: 7));
    expect(await orders.fetchHistory(reset: true), isFalse);
    expect(orders.finalList.single.id, 7);
    expect(orders.isLoading.value, isFalse);
  });

  test('double submit sends one POST and success refreshes history', () async {
    final response = Completer<http.Response>();
    var posts = 0;
    final orders = CustomHistoryController(
      fetchPage: (_) async => history([42]),
    );
    final recharge = controller(
      storage: MemoryStorage(),
      orders: orders,
      client: MockClient((_) {
        posts++;
        return response.future;
      }),
    );
    recharge.amountController.text = '30';
    final first = recharge.placeOrder();
    await recharge.placeOrder();
    await Future<void>.delayed(Duration.zero);
    expect(posts, 1);
    response.complete(http.Response('{"success":true}', 201));
    await first;
    expect(recharge.lastResult.value, RechargeSubmissionResult.accepted);
    expect(orders.finalList.single.id, 42);
    expect(recharge.amountController.text, isEmpty);
    expect(recharge.isLoading.value, isFalse);
    expect(recharge.recentOrderMinutes('0701234567'), 0);
    recharge.onClose();
  });

  test('timeout warns but never blocks the next order', () async {
    final storage = MemoryStorage();
    var posts = 0;
    final recharge = controller(
      storage: storage,
      timeout: const Duration(milliseconds: 1),
      client: MockClient((_) {
        posts++;
        return Completer<http.Response>().future;
      }),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(recharge.lastResult.value, RechargeSubmissionResult.unknown);
    expect(recharge.numberController.text, '0701234567');
    expect(recharge.recentOrderMinutes(), isNotNull);
    await recharge.placeOrder();
    expect(posts, 2);
    final reopened = controller(
      storage: storage,
      client: MockClient((_) async {
        posts++;
        return http.Response('{"success":true}', 201);
      }),
    );
    expect(reopened.recentOrderMinutes(), isNotNull);
    reopened.amountController.text = '30';
    await reopened.placeOrder();
    expect(posts, 3);
    expect(reopened.lastResult.value, RechargeSubmissionResult.accepted);
    recharge.onClose();
    reopened.onClose();
  });

  test('old saved lock from a previous version is cleared', () async {
    final storage = MemoryStorage();
    storage.values['afghan_pending_order_123'] = {'number': '0701234567'};
    final recharge = controller(
      storage: storage,
      client: MockClient((_) async => http.Response('{"success":true}', 201)),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(storage.values.containsKey('afghan_pending_order_123'), isFalse);
    recharge.onClose();
  });

  test('invalid amount never sends a POST', () async {
    var posts = 0;
    final recharge = controller(
      storage: MemoryStorage(),
      client: MockClient((_) async {
        posts++;
        return http.Response('{"success":true}', 201);
      }),
    );
    recharge.amountController.text = '29';
    await recharge.placeOrder();
    expect(posts, 0);
    expect(recharge.isLoading.value, isFalse);
    recharge.onClose();
  });

  test('failing duplicate-warning storage does not stop the order', () async {
    var posts = 0;
    final recharge = controller(
      storage: MemoryStorage()..failWrites = true,
      client: MockClient((_) async {
        posts++;
        return http.Response('{"success":true}', 201);
      }),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(posts, 1);
    expect(recharge.lastResult.value, RechargeSubmissionResult.accepted);
    recharge.onClose();
  });

  test('accepted order remains accepted when history refresh fails', () async {
    final orders = CustomHistoryController(
      fetchPage: (_) async => throw Exception('offline'),
    );
    orders.finalList.add(Order(id: 9));
    final recharge = controller(
      storage: MemoryStorage(),
      orders: orders,
      client: MockClient((_) async => http.Response('{"success":true}', 201)),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(recharge.lastResult.value, RechargeSubmissionResult.accepted);
    expect(recharge.numberController.text, isEmpty);
    expect(orders.finalList.single.id, 9);
    recharge.onClose();
  });

  test('rejection keeps the form, shows the server message and allows retry', () async {
    var posts = 0;
    final recharge = controller(
      storage: MemoryStorage(),
      client: MockClient((_) async {
        posts++;
        return http.Response('{"message":"Insufficient balance"}', 422);
      }),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(recharge.lastResult.value, RechargeSubmissionResult.rejected);
    expect(recharge.serverMessage.value, 'Insufficient balance');
    expect(recharge.numberController.text, '0701234567');
    expect(recharge.recentOrderMinutes(), isNull);
    await recharge.placeOrder();
    expect(posts, 2);
    recharge.onClose();
  });

  test('a late success after the user moved on only refreshes history', () async {
    final response = Completer<http.Response>();
    final orders = CustomHistoryController(
      fetchPage: (_) async => history([42]),
    );
    final recharge = controller(
      storage: MemoryStorage(),
      orders: orders,
      timeout: const Duration(milliseconds: 1),
      client: MockClient((_) => response.future),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    orders.finalList.clear();
    recharge.numberController.text = '0799999999';
    response.complete(http.Response('{"success":true}', 201));
    await pumpEventQueue();
    expect(orders.finalList.single.id, 42);
    expect(recharge.numberController.text, '0799999999');
    recharge.onClose();
  });

  testWidgets('timeout shows the uncertain dialog; resend shows a warning', (
    tester,
  ) async {
    var posts = 0;
    final recharge = controller(
      storage: MemoryStorage(),
      client: MockClient((_) async {
        posts++;
        throw TimeoutException('Server response unavailable');
      }),
    );
    recharge.amountController.text = '30';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => recharge.confirmOrder(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('RECHARGE_DUPLICATE_WARNING'), findsNothing);
    await tester.tap(find.text('CONFIRM'));
    await tester.pumpAndSettle();
    expect(find.text('RECHARGE_UNCERTAIN_TITLE'), findsOneWidget);
    expect(find.text('ORDER_SUBMITTED_SUCCESSFULLY'), findsNothing);
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('RECHARGE_DUPLICATE_WARNING'), findsOneWidget);
    await tester.tap(find.text('CONFIRM'));
    await tester.pumpAndSettle();
    expect(posts, 2);
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    recharge.onClose();
  });

  testWidgets('busy dialog ignores outside taps and system back', (
    tester,
  ) async {
    final response = Completer<http.Response>();
    final recharge = controller(
      storage: MemoryStorage(),
      client: MockClient((_) => response.future),
    );
    recharge.amountController.text = '30';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => recharge.confirmOrder(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CONFIRM'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    response.complete(http.Response('{"success":true}', 201));
    await tester.pumpAndSettle();
    expect(find.text('ORDER_SUBMITTED_SUCCESSFULLY'), findsOneWidget);
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    recharge.onClose();
  });
}
