import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/services/dashboard_service.dart';

import '../quick_recharge/qr_store.dart';
import '../quick_recharge/qr_strings.dart';

import '../global_controller/balance_controller.dart';
import '../global_controller/languages_controller.dart';
import '../models/dashboard_data_model.dart';

class DashboardController extends GetxController {
  // @override
  // void onInit() {
  //   fetchDashboardData();
  //   super.onInit();
  // }

  var isLoading = false.obs;

  var alldashboardData = DashboardDataModel().obs;

  Worker? _langWorker;

  @override
  void onInit() {
    super.onInit();
    // Reload with the new Accept-Language when the user switches language.
    _langWorker = reloadOnLanguageChange(fetchDashboardData);
  }

  @override
  void onClose() {
    _langWorker?.dispose();
    super.onClose();
  }

  /// Keeps the home widget's balance and texts (current language) up to
  /// date. Never throws: the widget is optional.
  Future<void> _syncQuickRechargeWidget() async {
    try {
      final balance = alldashboardData.value.data?.balance?.toString();
      if (balance != null) {
        final currency = GetStorage().read("currency_code")?.toString() ?? "";
        await QrStore.setBalance(balance, currency.isEmpty ? "AFN" : currency);
      }
      if (Get.isRegistered<LanguagesController>()) {
        await QrStore.saveLabels(
          QrStrings(
            Get.find<LanguagesController>().currentlanguage,
          ).widgetLabels(),
        );
      }
      await QrStore.refreshWidget();
    } catch (_) {}
  }

  UserBalanceController userBalanceController = Get.put(
    UserBalanceController(),
  );

  int _lastRequest = 0;
  int _shownRequest = 0;

  /// With [silent] the data on the screen stays there until the new one comes.
  Future<void> fetchDashboardData({bool silent = false}) async {
    // Signed out (logout opens a fresh home page): nothing to load.
    final token = GetStorage().read("userToken")?.toString() ?? "";
    if (token.isEmpty) return;

    try {
      if (!silent || alldashboardData.value.data == null) {
        isLoading.value = true;
      }
      final request = ++_lastRequest;
      await DashboardApi().fetchDashboard().then((value) {
        // A late answer must not replace a newer balance.
        if (request < _shownRequest) return;
        _shownRequest = request;
        alldashboardData.value = value;
        userBalanceController.balance.value = alldashboardData
            .value
            .data!
            .balance
            .toString();
      });
      _syncQuickRechargeWidget();
    } catch (e) {
      print("Error: $e");
    } finally {
      isLoading.value = false;
    }
  }
}
