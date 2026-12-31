import 'package:flutter/material.dart';

/// The status of an order, as the server sends it:
/// 0 pending, 1 confirmed, 2 rejected, 3 under process.
enum OrderStatus {
  pending("0", "PENDING", Color(0xffFFC107), Colors.grey),
  confirmed("1", "CONFIRMED", Colors.green, Colors.green),
  rejected("2", "REJECTED", Color(0xffFF4842), Colors.red),
  underProcess("3", "UNDER_PROCESS", Colors.blue, Colors.blue);

  const OrderStatus(this.code, this.labelKey, this.cardColor, this.textColor);

  /// The server's value, also used by the `order_status` filter.
  final String code;

  /// Translation key.
  final String labelKey;

  /// Border and header of the order card.
  final Color cardColor;

  /// Status text and its badge.
  final Color textColor;

  /// No more changes are expected from the server.
  bool get isFinal => this == confirmed || this == rejected;

  /// Unknown values count as pending: showing "Rejected" for an order that is
  /// still open could make the user submit it a second time.
  static OrderStatus parse(Object? value) {
    final code = value?.toString().trim();
    for (final status in values) {
      if (status.code == code) return status;
    }
    return pending;
  }
}
