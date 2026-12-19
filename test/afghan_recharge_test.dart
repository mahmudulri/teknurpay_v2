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

  test('only explicit responses resolve the outcome', () {
    expect(
      AfghanRechargeSubmission.classify(http.Response('{"success":true}', 201)),
      RechargeSubmissionResult.accepted,
    );
    expect(
      AfghanRechargeSubmission.classify(
        http.Response('{"success":false}', 422),
      ),
      RechargeSubmissionResult.rejected,
    );
    for (final status in [200, 409, 429, 500, 504]) {
      expect(
        AfghanRechargeSubmission.classify(
          http.Response('{"success":false}', status),
        ),
        RechargeSubmissionResult.unknown,
      );
    }
    expect(
      AfghanRechargeSubmission.classify(
        http.Response('<html>bad gateway</html>', 502),
      ),
      RechargeSubmissionResult.unknown,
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
    final storage = MemoryStorage();
    final orders = CustomHistoryController(
      fetchPage: (_) async => history([42]),
    );
    final recharge = controller(
      storage: storage,
      orders: orders,
      client: MockClient((_) {
        posts++;
        expect(storage.values.containsKey('afghan_pending_order_123'), isTrue);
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
    expect(orders.finalList.single.id, 42);
    expect(recharge.hasPendingOrder.value, isFalse);
    expect(recharge.amountController.text, isEmpty);
    expect(recharge.isLoading.value, isFalse);
    recharge.onClose();
  });

  test(
    'timeout persists the lock across controller recreation and history checks',
    () async {
      final storage = MemoryStorage();
      final response = Completer<http.Response>();
      var posts = 0;
      final recharge = controller(
        storage: storage,
        timeout: const Duration(milliseconds: 1),
        client: MockClient((_) {
          posts++;
          return response.future;
        }),
      );
      recharge.amountController.text = '30';
      await recharge.placeOrder();
      expect(recharge.hasPendingOrder.value, isTrue);
      await recharge.checkPendingOrder();
      await recharge.placeOrder();
      expect(posts, 1);
      final reopened = controller(
        storage: storage,
        client: MockClient((_) async {
          posts++;
          return http.Response('{"success":true}', 201);
        }),
      );
      reopened.restorePendingOrder();
      reopened.amountController.text = '30';
      await reopened.placeOrder();
      expect(reopened.hasPendingOrder.value, isTrue);
      expect(posts, 1);
      response.complete(http.Response('{"success":true}', 201));
      recharge.onClose();
      reopened.onClose();
    },
  );

  test('invalid amount or failed safety storage never sends a POST', () async {
    var posts = 0;
    final storage = MemoryStorage();
    final recharge = controller(
      storage: storage,
      client: MockClient((_) async {
        posts++;
        return http.Response('{"success":true}', 201);
      }),
    );
    recharge.amountController.text = '29';
    await recharge.placeOrder();
    expect(posts, 0);
    recharge.amountController.text = '30';
    storage.failWrites = true;
    await recharge.placeOrder();
    expect(posts, 0);
    expect(recharge.isLoading.value, isFalse);
    recharge.onClose();
  });

  test('accepted order remains accepted when history refresh fails', () async {
    final storage = MemoryStorage();
    final orders = CustomHistoryController(
      fetchPage: (_) async => throw Exception('offline'),
    );
    orders.finalList.add(Order(id: 9));
    final recharge = controller(
      storage: storage,
      orders: orders,
      client: MockClient((_) async => http.Response('{"success":true}', 201)),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(recharge.hasPendingOrder.value, isFalse);
    expect(recharge.pendingOrder, isNull);
    expect(recharge.numberController.text, isEmpty);
    expect(orders.finalList.single.id, 9);
    recharge.onClose();
  });

  test('explicit rejection allows a deliberate retry', () async {
    var posts = 0;
    final recharge = controller(
      storage: MemoryStorage(),
      client: MockClient((_) async {
        posts++;
        return http.Response('{"success":false}', 422);
      }),
    );
    recharge.amountController.text = '30';
    await recharge.placeOrder();
    expect(recharge.pendingOrder, isNull);
    expect(recharge.numberController.text, '0701234567');
    await recharge.placeOrder();
    expect(posts, 2);
    recharge.onClose();
  });

  test(
    'a late success response confirms only the original submission',
    () async {
      final response = Completer<http.Response>();
      final storage = MemoryStorage();
      final orders = CustomHistoryController(
        fetchPage: (_) async => history([42]),
      );
      final recharge = controller(
        storage: storage,
        orders: orders,
        timeout: const Duration(milliseconds: 1),
        client: MockClient((_) => response.future),
      );
      recharge.amountController.text = '30';
      await recharge.placeOrder();
      expect(recharge.hasPendingOrder.value, isTrue);
      response.complete(http.Response('{"success":true}', 201));
      await Future<void>.delayed(Duration.zero);
      expect(recharge.hasPendingOrder.value, isFalse);
      expect(recharge.pendingOrder, isNull);
      expect(orders.finalList.single.id, 42);
      recharge.onClose();
    },
  );

  test(
    'an old late response cannot unlock a different pending request',
    () async {
      final response = Completer<http.Response>();
      final storage = MemoryStorage();
      final recharge = controller(
        storage: storage,
        timeout: const Duration(milliseconds: 1),
        client: MockClient((_) => response.future),
      );
      recharge.amountController.text = '30';
      await recharge.placeOrder();
      await storage.write('afghan_pending_order_123', {
        'local_id': 'different-order',
      });
      response.complete(http.Response('{"success":true}', 201));
      await Future<void>.delayed(Duration.zero);
      expect(recharge.hasPendingOrder.value, isTrue);
      expect(recharge.pendingOrder?['local_id'], 'different-order');
      recharge.onClose();
    },
  );

  testWidgets(
    'timeout polls history three times and recheck never submits again',
    (tester) async {
      var posts = 0;
      var reads = 0;
      final orders = CustomHistoryController(
        fetchPage: (_) async {
          reads++;
          return history([42]);
        },
      );
      final recharge = controller(
        storage: MemoryStorage(),
        orders: orders,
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
      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();
      expect(find.text('AFGHAN_PENDING_TITLE'), findsOneWidget);
      expect(find.text('ORDER_SUBMISSION_FAILED'), findsNothing);
      expect(find.text('ORDER_SUBMITTED_SUCCESSFULLY'), findsNothing);
      expect(reads, 1);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(reads, 3);
      await tester.pump(const Duration(seconds: 12));
      expect(reads, 3);
      await tester.tap(find.text('AFGHAN_CHECK_STATUS'));
      await tester.pumpAndSettle();
      expect(reads, 4);
      expect(posts, 1);
      expect(recharge.hasPendingOrder.value, isTrue);
      await tester.tap(find.text('CLOSE'));
      await tester.pumpAndSettle();
      await recharge.placeOrder();
      expect(posts, 1);
      recharge.onClose();
    },
  );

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
