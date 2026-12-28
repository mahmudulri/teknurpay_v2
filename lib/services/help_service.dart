import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/help_model.dart';
import '../models/service_model.dart';
import '../utils/api_endpoints.dart';

class HelpServiceApi {
  final box = GetStorage();
  Future<HelpModel> fetchhelpdata() async {
    final url = Uri.parse("${ApiEndPoints.baseUrl}help-articles");
    // print(url);

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final helpModel = HelpModel.fromJson(json.decode(response.body));

      return helpModel;
    } else {
      throw Exception('Failed to fetch gateway');
    }
  }
}
