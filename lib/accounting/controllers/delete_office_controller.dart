import 'package:teknurpay/helpers/api_headers.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../../utils/api_endpoints.dart';
import 'office_list_controller.dart';

class DeleteOfficeController extends GetxController {
  final box = GetStorage();

  RxBool isLoading = false.obs;

  Future<void> deleteoffice(officeID) async {
    try {
      isLoading.value = true;

      // var headers = {'Content-Type': 'application/json'};
      var headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer ${box.read("userToken")}',
        'Accept-Language': ApiHeaders.languageIso,
      };
      var url = Uri.parse(
        "${ApiEndPoints.baseUrl}accounting/offices/$officeID",
      );

      http.Response response = await http.delete(url, headers: headers);

      // print("body${response.body}");
      print("statuscode${response.statusCode}");
      final results = jsonDecode(response.body);
      if (response.statusCode == 200) {
        // The controller of the page that is open now.
        if (Get.isRegistered<OfficeListController>()) {
          final offices = Get.find<OfficeListController>();
          offices.initialpage = 1;
          offices.finalList.clear();
          offices.fetchofficelist();
        }
        if (results["success"] == true) {
          Fluttertoast.showToast(
            msg: results["message"],
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.BOTTOM,
            timeInSecForIosWeb: 1,
            backgroundColor: Colors.green,
            textColor: Colors.white,
            fontSize: 16.0,
          );

          isLoading.value = false;
        } else {
          Get.snackbar(
            "Opps !",
            results["message"],
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          isLoading.value = false;
        }
      } else {
        Get.snackbar(
          "Opps !",
          results["message"],
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        isLoading.value = false;
      }
    } catch (e) {
      print(e.toString());
    }
  }
}
