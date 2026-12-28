import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/account_currency_model.dart';
import '../utils/api_endpoints.dart';

class AccountingCurrencyApi {
  final box = GetStorage();
  Future<AccountCurrencyModel> fetchCurrency() async {
    final url = Uri.parse(ApiEndPoints.baseUrl + "currencies");

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      print(response.body.toString());
      final currencyModel = AccountCurrencyModel.fromJson(
        json.decode(response.body),
      );

      return currencyModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
