import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/withdraw_list_model.dart';
import '../utils/api_endpoints.dart';

class WithdrawListApi {
  final box = GetStorage();
  Future<WithdrawListModel> fetchData() async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.withdrawrequests,
    );

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.statusCode.toString());
      print(response.body.toString());
      final withdrawlistModel = WithdrawListModel.fromJson(
        json.decode(response.body),
      );

      return withdrawlistModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
