import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import '../global_controller/languages_controller.dart';
import 'order_list_controller.dart';
import 'recharge_submission_controller.dart';
import '../widgets/recharge_status_panel.dart';

class ConfirmPinController extends RechargeSubmissionController {
  ConfirmPinController({
    LanguagesController? translations,
    OrderlistController? orders,
    GetStorage? storage,
    http.Client? client,
    String? Function()? accountId,
    Duration requestTimeout = const Duration(seconds: 30),
  }) : orderlistController = orders ?? Get.find<OrderlistController>(),
       super(
         translations: translations,
         storage: storage,
         client: client,
         accountId: accountId,
         requestTimeout: requestTimeout,
       );

  final OrderlistController orderlistController;
  final pinController = TextEditingController();
  final rechargebleAccountType = ''.obs;
  RxBool get loadsuccess => submissionAccepted;
  bool _launching = false;

  @override
  String get endpoint => 'place_order';
  @override
  String get pendingStoragePrefix => 'bundle_pending_order';
  @override
  String get submissionSummary => numberController.text.trim();
  @override
  String pendingSummary(Map<String, dynamic> record) => '${record["number"]}';
  @override
  Map<String, dynamic> get pendingDetails => {
    'number': numberController.text.trim(),
    'bundle_id': box.read('bundleID'),
    'account_type': rechargebleAccountType.value,
  };
  @override
  Map<String, dynamic> get requestBody => {
    'bundle_id': box.read('bundleID'),
    'rechargeble_account': numberController.text.trim(),
    'pin': pinController.text,
    if (rechargebleAccountType.value == 'ID' ||
        rechargebleAccountType.value == 'NUMBER')
      'rechargeble_account_type': rechargebleAccountType.value,
  };

  // Bundle prices are fixed by the selected product; there is no custom amount.
  @override
  bool validateAmount() =>
      pinController.text.length == 4 &&
      numberController.text.trim().isNotEmpty &&
      box.read('bundleID') != null;

  @override
  Future<bool> refreshOrderHistory() =>
      orderlistController.fetchOrderlistdata(reset: true);

  @override
  void onOrderAccepted() {
    super.onOrderAccepted();
    pinController.clear();
    rechargebleAccountType.value = '';
    // Do not remove bundleID: a delayed response may arrive while the user is
    // looking at another product. Each POST already captured its bundle ID.
  }

  @override
  void onOrderRejected() => pinController.clear();

  @override
  Widget? buildSuccessReceipt() {
    final details = confirmedOrderDetails;
    if (details == null) return null;
    final accountLabel = details['account_type'] == 'ID'
        ? 'ID'
        : 'RECHARGEABLE_ACCOUNT';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xffF3FAF7),
        border: Border.all(color: const Color(0xffDCF0E6)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            languagesController.tr(accountLabel),
            style: const TextStyle(fontSize: 12, color: Color(0xff64748B)),
          ),
          const SizedBox(height: 6),
          Text(
            '${details['number'] ?? ''}',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xff17694C),
            ),
          ),
        ],
      ),
    );
  }

  /// Replaces the entry dialog with an owned, non-dismissible progress route,
  /// then shows the outcome. The user stays on this screen and can recharge
  /// another number right away; nothing is ever locked.
  Future<void> placeOrder(BuildContext context) async {
    if (_launching || isLoading.value) return;
    if (!validateAmount()) return;
    _launching = true;
    try {
      final navigator = Navigator.of(context, rootNavigator: true);
      // Same number again within a few minutes: ask before sending.
      if (!await confirmDuplicate(context)) return;
      if (!navigator.mounted) return;
      // Capture and submit the form before disposing the social account selector.
      final submission = submitOrder();
      navigator.pop();
      final progress = DialogRoute<void>(
        context: navigator.context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            content: SingleChildScrollView(
              child: RechargeStatusPanel(
                processing: true,
                title: languagesController.tr('AFGHAN_PROCESSING'),
                message: languagesController.tr('AFGHAN_PLEASE_WAIT'),
              ),
            ),
          ),
        ),
      );
      navigator.push(progress);
      try {
        await submission;
      } finally {
        if (progress.isActive) navigator.removeRoute(progress);
      }
      if (navigator.mounted && lastResult.value != null) {
        await showResultDialog(navigator.context);
      }
    } finally {
      _launching = false;
    }
  }

  @override
  void onClose() {
    pinController.dispose();
    super.onClose();
  }
}
