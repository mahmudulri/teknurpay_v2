import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import 'package:teknurpay/models/province_model.dart';
import '../helpers/api_headers.dart';
import '../utils/api_endpoints.dart';

class ProvinceApi {
  final box = GetStorage();
  Future<ProvincesModel> fetchProvince() async {
    final url = Uri.parse(ApiEndPoints.publicUrl + "provinces");

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final provinceModel = ProvincesModel.fromJson(json.decode(response.body));

      return provinceModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
