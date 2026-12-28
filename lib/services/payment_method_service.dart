import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;

import '../helpers/api_headers.dart';
import '../models/branch_model.dart';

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
      // print(response.body.toString());
      final methodmodel = PaymentMethodModel.fromJson(
        json.decode(response.body),
      );

      return methodmodel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
