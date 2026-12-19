import 'dart:convert';
import 'package:http/http.dart' as http;

enum RechargeSubmissionResult { accepted, rejected, unknown }

class AfghanRechargeSubmission {
  static bool validAmount(String input) {
    final amount = double.tryParse(input.trim());
    return amount != null && amount.isFinite && amount >= 30;
  }

  // A transport error does not prove the server did not create an order.
  static RechargeSubmissionResult classify(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is! Map) return RechargeSubmissionResult.unknown;
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          body['success'] == true) {
        return RechargeSubmissionResult.accepted;
      }
      if (const [400, 401, 403, 404, 422].contains(response.statusCode) &&
          body['success'] == false) {
        return RechargeSubmissionResult.rejected;
      }
    } on FormatException {
      return RechargeSubmissionResult.unknown;
    }
    return RechargeSubmissionResult.unknown;
  }
}
