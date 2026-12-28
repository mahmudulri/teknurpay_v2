import 'dart:convert';

import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import 'package:teknurpay/models/slider_model.dart';

import '../helpers/api_headers.dart';
import '../models/dashboard_data_model.dart';
import '../utils/api_endpoints.dart';

class SlidersApi {
  final box = GetStorage();
  Future<SliderModel> fetchSliders() async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.sliders,
    );
    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.statusCode.toString());
      // print(response.body.toString());
      final dashboardModel = SliderModel.fromJson(json.decode(response.body));

      return dashboardModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
