import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;

import '../helpers/api_headers.dart';
import '../models/account_model.dart';
import '../models/branch_model.dart';

import '../utils/api_endpoints.dart';

class AccountlistApi {
  final box = GetStorage();
  Future<AccountModel> fetchaccountlist(id) async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl + "offices/${id}?include=accounts",
    );

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final accountlistModel = AccountModel.fromJson(
        json.decode(response.body),
      );

      return accountlistModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
