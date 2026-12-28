import 'dart:convert';
import 'package:http/http.dart' as http;

enum RechargeSubmissionResult { accepted, rejected, unknown }

class AfghanRechargeSubmission {
  static bool validAmount(String input) {
    final amount = double.tryParse(input.trim());
    return amount != null && amount.isFinite && amount >= 30;
  }

  static Object? _decode(http.Response response) {
    try {
      return jsonDecode(response.body);
    } on FormatException {
      return null;
    }
  }

  static bool? _successFlag(Object? body) {
    if (body is! Map) return null;
    final value = body['success'];
    if (value == true || value == 1 || value == 'true') return true;
    if (value == false || value == 0 || value == 'false') return false;
    return null;
  }

  /// accepted: the server confirmed the order.
  /// rejected: the server answered and did not create the order (any 4xx, or
  ///   an explicit `success: false`), e.g. low balance or validation errors.
  /// unknown: no clear answer (timeout, network error, 5xx without a body);
  ///   the order may or may not exist, so the user is warned, not blocked.
  static RechargeSubmissionResult classify(http.Response response) {
    final code = response.statusCode;
    final success = _successFlag(_decode(response));
    if (success == false) return RechargeSubmissionResult.rejected;
    if (code >= 200 && code < 300) {
      return success == true
          ? RechargeSubmissionResult.accepted
          : RechargeSubmissionResult.unknown;
    }
    if (code >= 400 && code < 500) return RechargeSubmissionResult.rejected;
    return RechargeSubmissionResult.unknown;
  }

  /// The server's own explanation (`message`, or the first validation error).
  static String? serverMessage(http.Response response) {
    final body = _decode(response);
    if (body is! Map) return null;
    final message = body['message'];
    if (message is String && message.trim().isNotEmpty) return message.trim();
    final errors = body['errors'];
    if (errors is Map) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) return '${value.first}';
        if (value is String && value.isNotEmpty) return value;
      }
    }
    return null;
  }
}
