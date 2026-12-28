import 'dart:convert';

import 'package:teknurpay/helpers/api_client.dart' as http;

import '../helpers/api_headers.dart';
import '../models/support_model.dart';
import '../utils/api_endpoints.dart';

/// Public: it answers a deactivated account too.
class SupportApi {
  Future<List<SupportContact>> fetchContacts() async {
    final response = await http
        .get(
          Uri.parse(
            ApiEndPoints.publicUrl +
                ApiEndPoints.otherendpoints.supportcontacts,
          ),
          headers: ApiHeaders.public(),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to fetch support contacts: ${response.statusCode}',
      );
    }
    final data = json.decode(response.body)["data"];
    return SupportContact.listFrom(data is Map ? data["contacts"] : null);
  }
}
