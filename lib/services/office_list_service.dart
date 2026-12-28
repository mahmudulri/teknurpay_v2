import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;

import '../helpers/api_headers.dart';
import '../models/office_list_model.dart';
import '../utils/api_endpoints.dart';

class OfficeListApi {
  final box = GetStorage();
  Future<OfficelistModel> fetchoffice(int pageNo) async {
    final url = Uri.parse("${ApiEndPoints.baseUrl}offices?page=${pageNo}");
    // print("order Url : " + url.toString());

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final officelistModel = OfficelistModel.fromJson(
        json.decode(response.body),
      );

      return officelistModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
