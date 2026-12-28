import 'package:get/get.dart';
import '../models/subreseller_details_model.dart';
import '../services/subreseller_details_service.dart';

class SubresellerDetailsController extends GetxController {
  @override
  // void onInit() {
  //   fetchSubResellerDetails();
  //   super.onInit();
  // }
  var isLoading = false.obs;

  var allsubresellerDetailsData = SubresellerDetailsModel().obs;

  int _lastRequest = 0;

  void fetchSubResellerDetails(String myid) async {
    // A slow answer for a reseller opened earlier must not replace this one.
    final request = ++_lastRequest;
    try {
      isLoading(true);
      await SubResellerDetailsApi().fetchSubResellerDetails(myid).then((value) {
        if (request != _lastRequest) return;
        allsubresellerDetailsData.value = value;

        isLoading(false);
      });
    } catch (e) {
      print(e.toString());
    }
  }
}
