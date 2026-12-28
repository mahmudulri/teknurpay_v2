import 'package:get/get.dart';

import '../controllers/country_list_controller.dart';
import '../controllers/district_controller.dart';
import '../controllers/province_controller.dart';
import '../controllers/sign_up_controller.dart';

class SignUpBinding implements Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SignUpController>(() => SignUpController());
    Get.lazyPut<CountryListController>(() => CountryListController());
    Get.lazyPut<ProvinceController>(() => ProvinceController());
    Get.lazyPut<DistrictController>(() => DistrictController());
  }
}
