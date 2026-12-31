import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;

import '../helpers/api_headers.dart';

import '../models/payment_method_model.dart';
import '../utils/api_endpoints.dart';

class PaymentMethodSApi {
  final box = GetStorage();
  Future<PaymentMethodModel> fetchmethod() async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.paymentmethod,
    );
    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // TEMP: prints the raw response as JSON. Remove after checking.
      if (kDebugMode) {
        debugPrint("PAYMENT_METHODS_JSON_START");
        debugPrint(
          const JsonEncoder.withIndent('  ').convert(
            json.decode(response.body),
          ),
        );
        debugPrint("PAYMENT_METHODS_JSON_END");
      }
      final methodmodel = PaymentMethodModel.fromJson(
        json.decode(response.body),
      );

      return methodmodel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
