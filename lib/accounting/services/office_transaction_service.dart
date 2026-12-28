import 'package:teknurpay/helpers/api_headers.dart';
import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;

import '../../utils/api_endpoints.dart';
import '../models/office_withtransaction_model.dart';

class OfficeTransactionApi {
  final box = GetStorage();
  Future<OfficeTransactionModel> fetchtransactions(int pageNo, int id) async {
    final url = Uri.parse(
      "${ApiEndPoints.baseUrl}accounting/offices/${id}?page=${pageNo}&include=transactions",
    );
    print("order Url : " + url.toString());

    var response = await http.get(
      url,
      headers: {'Authorization': 'Bearer ${box.read("userToken")}', 'Accept-Language': ApiHeaders.languageIso},
    );

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final transactionsModel = OfficeTransactionModel.fromJson(
        json.decode(response.body),
      );

      return transactionsModel;
    } else {
      throw Exception('Failed to fetch office transactions');
    }
  }
}
