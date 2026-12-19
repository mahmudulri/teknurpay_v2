import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import '../global_controller/languages_controller.dart';
import 'custom_history_controller.dart';
import 'recharge_submission_controller.dart';
import '../widgets/recharge_amount_summary.dart';
import '../widgets/recharge_status_panel.dart';

class CustomRechargeController extends RechargeSubmissionController {
  CustomRechargeController({
    LanguagesController? translations,
    CustomHistoryController? history,
    GetStorage? storage,
    http.Client? client,
    String? Function()? accountId,
    Duration requestTimeout = const Duration(seconds: 30),
    Duration statusCheckInterval = const Duration(seconds: 4),
  }) : customhistoryController = history ?? Get.find<CustomHistoryController>(),
       super(
         translations: translations,
         storage: storage,
         client: client,
         accountId: accountId,
         requestTimeout: requestTimeout,
         statusCheckInterval: statusCheckInterval,
       );

  final CustomHistoryController customhistoryController;

  @override
  Widget? buildSuccessReceipt() {
    final details = confirmedOrderDetails;
    if (details == null) return null;
    return RechargeSuccessReceipt(
      number: details['number']?.toString() ?? '',
      amount: details['amount']?.toString() ?? '',
      numberLabel: languagesController.tr('PHONE_NUMBER'),
      amountLabel: languagesController.tr('AMOUNT'),
    );
  }

  @override
  Widget buildOrderSummary({Map<String, dynamic>? record}) =>
      RechargeAmountSummary(
        number: record?['number']?.toString() ?? numberController.text.trim(),
        amount: record?['amount']?.toString() ?? amountController.text.trim(),
        numberLabel: languagesController.tr('PHONE_NUMBER'),
        amountLabel: languagesController.tr('AMOUNT'),
      );
  @override
  String get endpoint => 'custom-recharge';
  @override
  String get pendingStoragePrefix => 'afghan_pending_order';
  @override
  Map<String, dynamic> get requestBody => {
    'country_id': box.read('afghanistan_id'),
    'rechargeble_account': numberController.text.trim(),
    'amount': amountController.text.trim(),
  };
  @override
  Future<bool> refreshOrderHistory() =>
      customhistoryController.fetchHistory(reset: true);

  Future<void> placeOrder() => submitOrder();
}
