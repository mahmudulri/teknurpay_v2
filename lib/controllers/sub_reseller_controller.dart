import 'package:get/get.dart';

import '../models/sub_reseller_model.dart';
import '../services/sub_reseller_service.dart';

class SubresellerController extends GetxController {
  var isLoading = false.obs;

  var allsubresellerData = SubResellerModel().obs;

  int _lastRequest = 0;

  /// With [silent] the list on the screen stays there until the new one comes.
  void fetchSubReseller({bool silent = false}) async {
    final request = ++_lastRequest;
    try {
      if (!silent || allsubresellerData.value.data == null) isLoading(true);
      final value = await SubResellerApi().fetchSubReseller();
      if (request != _lastRequest) return; // a newer request is running
      allsubresellerData.value = value;
      isLoading(false);
    } catch (e) {
      print(e.toString());
      if (request == _lastRequest && allsubresellerData.value.data != null) {
        isLoading(false);
      }
    }
  }
}
