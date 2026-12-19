import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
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
    Duration statusCheckInterval = const Duration(seconds: 4),
  }) : orderlistController = orders ?? Get.find<OrderlistController>(),
       super(
         translations: translations,
         storage: storage,
         client: client,
         accountId: accountId,
         requestTimeout: requestTimeout,
         statusCheckInterval: statusCheckInterval,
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

  bool get hasUnresolvedOrder => pendingOrder != null;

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

  Future<void> _showSuccessDialog(BuildContext context) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      content: SingleChildScrollView(
        child: RechargeStatusPanel(
          title: languagesController.tr('ORDER_SUBMITTED_SUCCESSFULLY'),
          message: languagesController.tr('CHECK_ORDER_STATUS_IN_ORDERS'),
          receipt: buildSuccessReceipt(),
        ),
      ),
      actions: [
        SizedBox(
          width: 360,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xff15956B),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(languagesController.tr('CLOSE')),
          ),
        ),
      ],
    ),
  );

  /// Shows the unresolved order's status in place; the user stays on the
  /// recharge screen and is never sent to Orders.
  Future<void> showPendingOrder(BuildContext context) => confirmOrder(context);

  /// Replaces the entry dialog with an owned, non-dismissible progress route.
  /// Whatever the outcome, the user stays on this screen so they can recharge
  /// another number right away.
  Future<void> placeOrder(BuildContext context) async {
    if (_launching || isLoading.value) return;
    if (hasUnresolvedOrder) {
      final navigator = Navigator.of(context, rootNavigator: true);
      navigator.pop();
      if (navigator.mounted) await showPendingOrder(navigator.context);
      return;
    }
    if (!validateAmount()) return;
    _launching = true;
    final navigator = Navigator.of(context, rootNavigator: true);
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
      if (progress.isActive) navigator.removeRoute(progress);
      if (loadsuccess.value) {
        if (navigator.mounted) await _showSuccessDialog(navigator.context);
      } else if (hasPendingOrder.value) {
        if (navigator.mounted) await showPendingOrder(navigator.context);
      } else if (navigator.mounted) {
        await showDialog<void>(
          context: navigator.context,
          builder: (context) => AlertDialog(
            title: Text(languagesController.tr('FAILED')),
            content: Text(languagesController.tr('ORDER_SUBMISSION_FAILED')),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(languagesController.tr('CLOSE')),
              ),
            ],
          ),
        );
      }
    } finally {
      if (progress.isActive) navigator.removeRoute(progress);
      _launching = false;
    }
  }

  @override
  void onClose() {
    pinController.dispose();
    super.onClose();
  }
}
