import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/recharge_config_model.dart';

import '../utils/api_endpoints.dart';

class RechargeConfigApi {
  final box = GetStorage();
  Future<RechargeConfigModel> fetchconfig() async {
    final url = Uri.parse(
      "${ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.rechargeconfig}",
    );
    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      print(response.body.toString());
      final rechargeconfigModel = RechargeConfigModel.fromJson(
        json.decode(response.body),
      );

      return rechargeconfigModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
