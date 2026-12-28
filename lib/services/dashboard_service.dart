import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/dashboard_data_model.dart';
import '../utils/api_endpoints.dart';

class DashboardApi {
  final box = GetStorage();

  Future<DashboardDataModel> fetchDashboard() async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.dashboard,
    );

    final response = await http.get(url, headers: ApiHeaders.authenticated());

    final decoded = json.decode(response.body);
    // print("STATUS: ${response.statusCode}");
    // print("BODY: ${response.body}");

    if (response.statusCode == 200) {
      return DashboardDataModel.fromJson(decoded);
    }

    throw Exception('Failed to fetch dashboard');
  }
}
