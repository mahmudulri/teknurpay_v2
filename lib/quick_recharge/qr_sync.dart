import 'dart:io';

import '../helpers/order_status.dart';
import 'qr_store.dart';

/// One custom (Afghan) recharge order from the order history.
class QrOrderInfo {
  const QrOrderInfo({
    required this.id,
    required this.number,
    required this.amount,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String number;
  final double? amount;

  /// Server status, see [OrderStatus].
  final String status;
  final DateTime? createdAt;

  /// From an `orders` API row (custom recharge history).
  static QrOrderInfo? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final bundle = raw['bundle'];
    return QrOrderInfo(
      id: raw['id']?.toString() ?? '',
      number: raw['rechargeble_account']?.toString() ?? '',
      amount: double.tryParse(
        (bundle is Map ? bundle['amount'] : raw['amount'])?.toString() ?? '',
      ),
      status: raw['status']?.toString() ?? '',
      createdAt: DateTime.tryParse(raw['created_at']?.toString() ?? ''),
    );
  }
}

/// Keeps the widget's last recharge status in step with the order history,
/// so a pending recharge turns into Success / Rejected once the operator
/// has processed it. Called by the app when it loads the Afghan recharge
/// history, by the popup when it opens, and in the background while the
/// status is still open (QuickRechargeWidgetProvider.kt).
class QrSync {
  QrSync._();

  /// Orders more than this far from the recharge time are not the same one.
  /// Wide on purpose: some servers send local time without a zone.
  static const _window = Duration(hours: 14);

  static String _status(OrderStatus server) => switch (server) {
    OrderStatus.pending => QrStore.statusPending,
    OrderStatus.confirmed => QrStore.statusSuccess,
    OrderStatus.rejected => QrStore.statusRejected,
    OrderStatus.underProcess => QrStore.statusProcessing,
  };

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  /// The order for [number] / [amount] placed around [time], or the one with
  /// [orderId] when the server told us its id. [strict] ignores orders
  /// created before [time] (an older recharge of the same number/amount).
  static QrOrderInfo? match(
    List<QrOrderInfo> orders, {
    required String number,
    required String amount,
    required DateTime time,
    String? orderId,
    bool strict = false,
  }) {
    if (orderId != null && orderId.isNotEmpty) {
      for (final o in orders) {
        if (o.id == orderId) return o;
      }
    }
    final digits = _digits(number);
    final value = double.tryParse(amount);
    QrOrderInfo? best;
    Duration? bestGap;
    for (final o in orders) {
      if (_digits(o.number) != digits || o.createdAt == null) continue;
      if (value != null &&
          o.amount != null &&
          (o.amount! - value).abs() > .01) {
        continue;
      }
      final diff = o.createdAt!.difference(time);
      // strict: only an order created after this submission counts.
      if (strict && diff < const Duration(minutes: -5)) continue;
      final gap = diff.abs();
      if (gap > _window) continue;
      if (bestGap == null || gap < bestGap) {
        best = o;
        bestGap = gap;
      }
    }
    return best;
  }

  /// Updates the widget from [orders] (newest history page). Never throws.
  static Future<void> fromOrders(List<QrOrderInfo> orders) async {
    try {
      if (!Platform.isAndroid || orders.isEmpty) return;
      var changed = false;

      final last = await QrStore.lastRecharge();
      if (last != null && !last.isFinal) {
        final order = match(
          orders,
          number: last.number,
          amount: last.amount,
          time: last.time,
          orderId: last.orderId,
          strict: true,
        );
        if (order != null) {
          final server = OrderStatus.parse(order.status);
          final status = _status(server);
          await QrStore.updateLastStatus(
            status,
            isFinal: server.isFinal,
            orderId: order.id.isEmpty ? null : order.id,
          );
          changed = changed || status != last.status;
        }
      }

      await QrStore.markSynced();
      if (changed) await QrStore.refreshWidget();
    } catch (_) {}
  }
}
