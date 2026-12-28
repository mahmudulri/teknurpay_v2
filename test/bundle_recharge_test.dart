import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teknurpay/controllers/confirm_pin_controller.dart';
import 'package:teknurpay/controllers/order_list_controller.dart';
import 'package:teknurpay/models/orders_list_model.dart' as models;
import 'package:teknurpay/services/afghan_recharge_submission.dart';
import 'afghan_recharge_test.dart' show MemoryStorage, TestLanguages;

models.OrderListModel ordersResponse([List<int> ids = const [42]]) =>
    models.OrderListModel(
      success: true,
      data: models.Data(orders: ids.map((id) => models.Order(id: id)).toList()),
    );

ConfirmPinController bundleController({
  required MemoryStorage storage,
  required MockClient client,
  OrderlistController? orders,
  Duration timeout = const Duration(seconds: 30),
}) =>
    ConfirmPinController(
        translations: TestLanguages(),
        storage: storage,
        client: client,
        orders:
            orders ??
            OrderlistController(fetchPage: (_) async => ordersResponse()),
        accountId: () => '123',
        requestTimeout: timeout,
      )
      ..numberController.text = ' 0701234567 '
      ..pinController.text = '1234';

Widget formHost(ConfirmPinController controller) => MaterialApp(
  home: Builder(
    builder: (context) => Scaffold(
      body: Column(
        children: [
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                content: TextButton(
                  onPressed: () => controller.placeOrder(dialogContext),
                  child: const Text('Submit'),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  for (final accountType in ['', 'ID', 'NUMBER']) {
    test(
      'bundle payload preserves account type $accountType without storing PIN',
      () async {
        final storage = MemoryStorage();
        storage.values['bundleID'] = '7';
        final response = Completer<http.Response>();
        var posts = 0;
        final recharge = bundleController(
          storage: storage,
          client: MockClient((request) {
            posts++;
            expect(request.url.path.endsWith('place_order'), isTrue);
            final body = jsonDecode(request.body) as Map;
            expect(body['bundle_id'], '7');
            expect(body['rechargeble_account'], '0701234567');
            expect(body['pin'], '1234');
            expect(body.containsKey('amount'), isFalse);
            expect(
              body['rechargeble_account_type'],
              accountType.isEmpty ? null : accountType,
            );
            final recent =
                storage.values['bundle_pending_order_recent_123'] as Map;
            expect(recent.keys, ['0701234567']);
            return response.future;
          }),
        );
        recharge.rechargebleAccountType.value = accountType;
        final first = recharge.submitOrder();
        await recharge.submitOrder();
        await Future<void>.delayed(Duration.zero);
        expect(posts, 1);
        response.complete(http.Response('{"success":true}', 201));
        await first;
        expect(recharge.loadsuccess.value, isTrue);
        expect(recharge.pinController.text, isEmpty);
        expect(recharge.rechargebleAccountType.value, isEmpty);
        expect(recharge.orderlistController.finalList.single.id, 42);
        recharge.onClose();
      },
    );
  }

  test('bundle timeout does not block another bundle order', () async {
    final storage = MemoryStorage();
    storage.values['bundleID'] = '7';
    var posts = 0;
    final recharge = bundleController(
      storage: storage,
      timeout: const Duration(milliseconds: 1),
      client: MockClient((_) {
        posts++;
        return Completer<http.Response>().future;
      }),
    );
    await recharge.submitOrder();
    expect(recharge.lastResult.value, RechargeSubmissionResult.unknown);
    expect(recharge.loadsuccess.value, isFalse);
    storage.values['bundleID'] = 'another-product';
    await recharge.submitOrder();
    expect(posts, 2);
    recharge.onClose();
  });

  testWidgets(
    'accepted bundle stays on the screen and shows success',
    (tester) async {
      final storage = MemoryStorage();
      storage.values['bundleID'] = '7';
      final response = Completer<http.Response>();
      final recharge = bundleController(
        storage: storage,
        client: MockClient((_) => response.future),
      );
      await tester.pumpWidget(formHost(recharge));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      response.complete(http.Response('{"success":true}', 201));
      await tester.pumpAndSettle();
      expect(find.text('ORDER_SUBMITTED_SUCCESSFULLY'), findsOneWidget);
      expect(find.text('0701234567'), findsOneWidget);
      await tester.tap(find.text('CLOSE'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      // Still on the recharge form, ready for the next number.
      expect(find.text('Open'), findsOneWidget);
      expect(recharge.numberController.text, isEmpty);
      expect(recharge.orderlistController.finalList.single.id, 42);
      recharge.onClose();
    },
  );

  testWidgets(
    'server timeout shows the uncertain dialog and leaves the screen usable',
    (tester) async {
      final storage = MemoryStorage();
      storage.values['bundleID'] = '7';
      var posts = 0;
      final recharge = bundleController(
        storage: storage,
        client: MockClient((_) async {
          posts++;
          return http.Response('Gateway timeout', 504);
        }),
      );
      await tester.pumpWidget(formHost(recharge));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(find.text('RECHARGE_UNCERTAIN_TITLE'), findsOneWidget);
      expect(find.text('FAILED'), findsNothing);
      await tester.tap(find.text('CLOSE'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(posts, 1);
      // Same number again: warned first; cancelling sends nothing.
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(find.text('RECHARGE_DUPLICATE_TITLE'), findsOneWidget);
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(posts, 1);
      // Confirming the warning sends it.
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();
      expect(posts, 2);
      await tester.tap(find.text('CLOSE'));
      await tester.pumpAndSettle();
      recharge.onClose();
    },
  );

  testWidgets('rejection shows the server message', (tester) async {
    final storage = MemoryStorage();
    storage.values['bundleID'] = '7';
    final recharge = bundleController(
      storage: storage,
      client: MockClient(
        (_) async => http.Response(
          '{"success":false,"message":"Insufficient balance"}',
          400,
        ),
      ),
    );
    await tester.pumpWidget(formHost(recharge));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(find.text('FAILED'), findsOneWidget);
    expect(find.text('Insufficient balance'), findsOneWidget);
    expect(recharge.recentOrderMinutes(), isNull);
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();
    recharge.onClose();
  });
}
