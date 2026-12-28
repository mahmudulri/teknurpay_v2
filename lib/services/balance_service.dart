import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;

import '../helpers/api_headers.dart';
import '../models/balance_model.dart';
import '../models/branch_model.dart';

import '../utils/api_endpoints.dart';

class BalanceApi {
  final box = GetStorage();
  Future<BalanceModel> fetchbalance(officeID) async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl +
          "offices/${officeID}?include=accounts.transactions&include_summary=1",
    );

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final balanceModel = BalanceModel.fromJson(json.decode(response.body));

      return balanceModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
