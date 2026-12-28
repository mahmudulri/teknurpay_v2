import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/service_model.dart';
import '../utils/api_endpoints.dart';

class ServiceListApi {
  final box = GetStorage();
  Future<ServiceModel> fetchservicelist() async {
    final url = Uri.parse(
      "${ApiEndPoints.baseUrl}services?service_category_id=${box.read("service_category_id")}&country_id=${box.read("country_id")}",
    );
    // print(url);

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final servicelistModel = ServiceModel.fromJson(
        json.decode(response.body),
      );

      return servicelistModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
