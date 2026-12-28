import 'package:teknurpay/helpers/api_headers.dart';
import 'dart:convert';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import 'package:teknurpay/accounting/models/counter_party_model.dart';
import '../../utils/api_endpoints.dart';

class CounterpartyApi {
  final box = GetStorage();
  Future<CounterPartyModel> fetchcounterpary(int pageNo) async {
    final url = Uri.parse(
      "${ApiEndPoints.baseUrl}accounting/counterparties?page=${pageNo}&per_page=25",
    );
    print("order Url : " + url.toString());

    var response = await http.get(
      url,
      headers: {'Authorization': 'Bearer ${box.read("userToken")}', 'Accept-Language': ApiHeaders.languageIso},
    );

    if (response.statusCode == 200) {
      // print(response.body.toString());
      final alltransactions = CounterPartyModel.fromJson(
        json.decode(response.body),
      );

      return alltransactions;
    } else {
      throw Exception('Failed to fetch counter party');
    }
  }
}
