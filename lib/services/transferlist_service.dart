import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../models/transferlist_model.dart';
import '../utils/api_endpoints.dart';
import 'dart:convert';

class TransferlistApi {
  final box = GetStorage();

  Future<TransferListModel> fetchtransferlist() async {
    final url = Uri.parse(
      ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.earningtransfer,
    );
    final response = await http.get(url, headers: ApiHeaders.authenticated());

    if (response.statusCode == 200) {
      print(response.body.toString());
      final transferlistmode = TransferListModel.fromJson(
        json.decode(response.body),
      );
      return transferlistmode;
    } else {
      throw Exception("Failde to fetch gateway");
    }
  }
}
