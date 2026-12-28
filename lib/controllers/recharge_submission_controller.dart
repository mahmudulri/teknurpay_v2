import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/helpers/api_client.dart' as http;
import 'package:teknurpay/global_controller/languages_controller.dart';
import 'package:teknurpay/utils/api_endpoints.dart';
import '../services/afghan_recharge_submission.dart';
import 'dashboard_controller.dart';
import '../widgets/recharge_dialog_controls.dart';
import '../widgets/recharge_status_panel.dart';

enum _RechargeState { confirm, submitting, uncertain, success, failure }

/// Sends a recharge order and shows its outcome. Nothing is ever blocked: an
/// unclear result only shows a warning, and sending again to a number that
/// got an order in the last [duplicateWindow] asks the user to check first.
abstract class RechargeSubmissionController extends GetxController {
  RechargeSubmissionController({
    LanguagesController? translations,
    GetStorage? storage,
    http.Client? client,
    String? Function()? accountId,
    this.requestTimeout = const Duration(seconds: 30),
  }) : languagesController = translations ?? Get.find<LanguagesController>(),
       box = storage ?? GetStorage(),
       _client = client ?? http.GuardedClient(),
       _accountId = accountId;

  static const duplicateWindow = Duration(minutes: 10);

  String get endpoint;
  String get pendingStoragePrefix;
  Map<String, dynamic> get requestBody;
  Future<bool> refreshOrderHistory();
  final submissionAccepted = false.obs;
  Map<String, dynamic>? confirmedOrderDetails;
  Widget? buildSuccessReceipt() => null;

  Map<String, dynamic> get pendingDetails => {
    'number': numberController.text.trim(),
    'amount': amountController.text.trim(),
  };

  String get submissionSummary =>
      '${numberController.text.trim()} / ${amountController.text.trim()} AFN';
  String pendingSummary(Map<String, dynamic> record) =>
      '${record["number"]} / ${record["amount"]} AFN';

  Widget buildOrderSummary({Map<String, dynamic>? record}) => Text(
    record == null ? submissionSummary : pendingSummary(record),
    textDirection: TextDirection.ltr,
  );

  void onOrderAccepted() {
    numberController.clear();
    amountController.clear();
    amountError.value = '';
  }

  void onOrderRejected() {}

  final numberController = TextEditingController();
  final amountController = TextEditingController();
  final LanguagesController languagesController;
  final GetStorage box;
  final http.Client _client;
  final String? Function()? _accountId;
  final Duration requestTimeout;
  final isLoading = false.obs;
  final amountError = ''.obs;
  final lastResult = Rxn<RechargeSubmissionResult>();
  final serverMessage = RxnString();
  final _state = _RechargeState.confirm.obs;
  final _historyFailed = false.obs;
  Map<String, dynamic>? _lastDetails;
  bool _dialogOpen = false;
  bool _closed = false;
  int _submissionId = 0;

  String? get _userId {
    if (_accountId != null) return _accountId();
    if (!Get.isRegistered<DashboardController>()) return null;
    return Get.find<DashboardController>()
        .alldashboardData
        .value
        .data
        ?.userInfo
        ?.id
        ?.toString();
  }

  String? get _recentKey {
    final id = _userId;
    return id == null ? null : '${pendingStoragePrefix}_recent_$id';
  }

  /// Number → send time (ms) of orders sent within [duplicateWindow].
  Map<String, int> _recentOrders() {
    final key = _recentKey;
    final raw = key == null ? null : box.read(key);
    if (raw is! Map) return {};
    final cutoff = DateTime.now()
        .subtract(duplicateWindow)
        .millisecondsSinceEpoch;
    return {
      for (final entry in raw.entries)
        if (entry.value is int && (entry.value as int) > cutoff)
          '${entry.key}': entry.value as int,
    };
  }

  Future<void> _saveRecent(Map<String, int> orders) async {
    final key = _recentKey;
    if (key == null) return;
    try {
      await box.write(key, orders);
    } catch (_) {
      // The duplicate warning is a convenience; never fail an order over it.
    }
  }

  Future<void> _rememberOrder(String number) async {
    final orders = _recentOrders();
    orders[number] = DateTime.now().millisecondsSinceEpoch;
    await _saveRecent(orders);
  }

  Future<void> _forgetOrder(String number) async {
    final orders = _recentOrders();
    if (orders.remove(number) != null) await _saveRecent(orders);
  }

  /// Minutes since an order was last sent to [number] (current number field
  /// when omitted), or null if none within [duplicateWindow].
  int? recentOrderMinutes([String? number]) {
    final sentAt = _recentOrders()[number ?? numberController.text.trim()];
    if (sentAt == null) return null;
    return DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(sentAt))
        .inMinutes;
  }

  String duplicateWarning(int minutes) => languagesController
      .tr('RECHARGE_DUPLICATE_WARNING')
      .replaceAll('{m}', '${minutes < 1 ? 1 : minutes}');

  /// Removes the blocking lock older app versions saved on this device.
  void _clearLegacyLock() {
    final id = _userId;
    if (id != null) unawaited(box.remove('${pendingStoragePrefix}_$id'));
  }

  Widget _duplicateNotice(int minutes) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xffFFF7E6),
      border: Border.all(color: const Color(0xffF5C26B)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.warning_amber_rounded,
          color: Color(0xffD97706),
          size: 20,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            duplicateWarning(minutes),
            style: const TextStyle(fontSize: 13, color: Color(0xff92400E)),
          ),
        ),
      ],
    ),
  );

  /// For flows without a confirm step (bundles): asks before sending again to
  /// a number that recently got an order. Returns true to go ahead.
  Future<bool> confirmDuplicate(BuildContext context) async {
    final minutes = recentOrderMinutes();
    if (minutes == null) return true;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: RechargeDialogHeading(
          title: languagesController.tr('RECHARGE_DUPLICATE_TITLE'),
        ),
        content: _duplicateNotice(minutes),
        actions: [
          SizedBox(
            width: 440,
            child: RechargeDialogActions(
              onConfirm: () => Navigator.of(dialogContext).pop(true),
              confirmLabel: languagesController.tr('CONFIRM'),
              cancelLabel: languagesController.tr('CANCEL'),
              onCancel: () => Navigator.of(dialogContext).pop(false),
            ),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  bool validateAmount() {
    final valid = AfghanRechargeSubmission.validAmount(amountController.text);
    amountError.value = valid
        ? ''
        : languagesController.tr('AFGHAN_MIN_AMOUNT');
    return valid;
  }

  /// Confirm → send → result, all in one dialog.
  Future<void> confirmOrder(BuildContext context) async {
    if (_dialogOpen || isLoading.value) return;
    if (!validateAmount()) return;
    if (numberController.text.trim().isEmpty) return;
    _state.value = _RechargeState.confirm;
    _historyFailed.value = false;
    await _openDialog(context, recentMinutes: recentOrderMinutes());
  }

  /// Shows the outcome of the last [submitOrder].
  Future<void> showResultDialog(BuildContext context) async {
    if (_dialogOpen) return;
    await _openDialog(context);
  }

  Future<void> _openDialog(BuildContext context, {int? recentMinutes}) async {
    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Obx(() {
          final state = _state.value;
          final busy = isLoading.value;
          final statusPanel = busy || state == _RechargeState.success;
          final title = switch (state) {
            _RechargeState.submitting => 'AFGHAN_PROCESSING',
            _RechargeState.uncertain => 'RECHARGE_UNCERTAIN_TITLE',
            _RechargeState.success => 'SUCCESS',
            _RechargeState.failure => 'FAILED',
            _RechargeState.confirm => 'ARE_YOU_SURE_TO_TRANSFER',
          };
          return PopScope(
            canPop: !busy,
            child: AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 0),
              contentPadding: EdgeInsets.fromLTRB(
                24,
                statusPanel ? 28 : 0,
                24,
                8,
              ),
              actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: statusPanel
                  ? null
                  : RechargeDialogHeading(title: languagesController.tr(title)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy) ...[
                      RechargeStatusPanel(
                        processing: true,
                        title: languagesController.tr('AFGHAN_PROCESSING'),
                        message: languagesController.tr('AFGHAN_PLEASE_WAIT'),
                      ),
                    ] else if (state == _RechargeState.uncertain) ...[
                      const Icon(
                        Icons.help_outline_rounded,
                        size: 48,
                        color: Color(0xffD97706),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        languagesController.tr('RECHARGE_UNCERTAIN_MESSAGE'),
                        textAlign: TextAlign.center,
                      ),
                      if (_lastDetails != null) ...[
                        const SizedBox(height: 12),
                        buildOrderSummary(record: _lastDetails),
                      ],
                    ] else if (state == _RechargeState.success) ...[
                      RechargeStatusPanel(
                        title: languagesController.tr(
                          'ORDER_SUBMITTED_SUCCESSFULLY',
                        ),
                        message: languagesController.tr(
                          'CHECK_ORDER_STATUS_IN_ORDERS',
                        ),
                        receipt: buildSuccessReceipt(),
                      ),
                    ] else if (state == _RechargeState.failure)
                      Text(
                        serverMessage.value ??
                            languagesController.tr('ORDER_SUBMISSION_FAILED'),
                        textAlign: TextAlign.center,
                      )
                    else ...[
                      buildOrderSummary(),
                      if (recentMinutes != null)
                        _duplicateNotice(recentMinutes),
                    ],
                    if (_historyFailed.value &&
                        state == _RechargeState.success) ...[
                      const SizedBox(height: 12),
                      Text(
                        languagesController.tr('AFGHAN_HISTORY_FAILED'),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
              actionsAlignment: MainAxisAlignment.center,
              actions: busy
                  ? []
                  : [
                      if (state == _RechargeState.confirm)
                        SizedBox(
                          width: 440,
                          child: RechargeDialogActions(
                            onConfirm: submitOrder,
                            confirmLabel: languagesController.tr('CONFIRM'),
                            cancelLabel: languagesController.tr('CANCEL'),
                            onCancel: () => Navigator.of(dialogContext).pop(),
                          ),
                        ),
                      if (_historyFailed.value &&
                          state == _RechargeState.success)
                        TextButton(
                          onPressed: _refreshHistory,
                          child: Text(
                            languagesController.tr('AFGHAN_REFRESH_ORDERS'),
                          ),
                        ),
                      if (state == _RechargeState.success)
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
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: Text(languagesController.tr('CLOSE')),
                          ),
                        ),
                      if (state != _RechargeState.confirm &&
                          state != _RechargeState.success)
                        OutlinedButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: Text(languagesController.tr('CLOSE')),
                        ),
                    ],
            ),
          );
        }),
      );
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> submitOrder() async {
    if (isLoading.value || !validateAmount()) return;
    final number = numberController.text.trim();
    if (number.isEmpty) return;
    final body = requestBody;
    final details = pendingDetails;
    final submission = ++_submissionId;
    isLoading.value = true;
    submissionAccepted.value = false;
    lastResult.value = null;
    serverMessage.value = null;
    _lastDetails = details;
    _historyFailed.value = false;
    _state.value = _RechargeState.submitting;
    _clearLegacyLock();
    await _rememberOrder(number);
    var result = RechargeSubmissionResult.unknown;
    String? message;
    try {
      var timedOut = false;
      final request = _client.post(
        Uri.parse('${ApiEndPoints.baseUrl}$endpoint'),
        body: jsonEncode(body),
        headers: {
          'Authorization': 'Bearer ${box.read("userToken")}',
          'Accept': 'application/json',
          'Accept-Language': box.read<String>('language_iso') ?? 'en',
          'Content-Type': 'application/json',
        },
      );
      // A reply that arrives after the timeout still settles the outcome.
      unawaited(
        request.then<void>((response) async {
          if (!timedOut || _closed) return;
          await _onLateResponse(response, submission, number);
        }, onError: (Object _, StackTrace __) {}),
      );
      final response = await request.timeout(
        requestTimeout,
        onTimeout: () {
          timedOut = true;
          throw TimeoutException('Recharge response not received');
        },
      );
      result = AfghanRechargeSubmission.classify(response);
      message = AfghanRechargeSubmission.serverMessage(response);
    } catch (_) {
      result = RechargeSubmissionResult.unknown;
    }
    try {
      await _applyResult(result, message, number, details);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _applyResult(
    RechargeSubmissionResult result,
    String? message,
    String number,
    Map<String, dynamic> details,
  ) async {
    if (_closed) return;
    lastResult.value = result;
    switch (result) {
      case RechargeSubmissionResult.accepted:
        confirmedOrderDetails = details;
        submissionAccepted.value = true;
        onOrderAccepted();
        if (Get.isRegistered<DashboardController>()) {
          Get.find<DashboardController>().fetchDashboardData();
        }
        await _refreshHistory();
        if (_closed) return;
        _state.value = _RechargeState.success;
        break;
      case RechargeSubmissionResult.rejected:
        // The server said no: no duplicate risk, so drop the warning.
        await _forgetOrder(number);
        if (_closed) return;
        submissionAccepted.value = false;
        serverMessage.value = message;
        onOrderRejected();
        _state.value = _RechargeState.failure;
        break;
      case RechargeSubmissionResult.unknown:
        _state.value = _RechargeState.uncertain;
        unawaited(_refreshHistory());
        break;
    }
  }

  Future<void> _onLateResponse(
    http.Response response,
    int submission,
    String number,
  ) async {
    final result = AfghanRechargeSubmission.classify(response);
    if (result == RechargeSubmissionResult.unknown) return;
    final stillShowing =
        submission == _submissionId &&
        !isLoading.value &&
        _state.value == _RechargeState.uncertain &&
        _dialogOpen;
    if (stillShowing) {
      await _applyResult(
        result,
        AfghanRechargeSubmission.serverMessage(response),
        number,
        _lastDetails ?? const {},
      );
      return;
    }
    // The user has moved on: don't touch the form, only sync lists/warnings.
    if (result == RechargeSubmissionResult.rejected) {
      await _forgetOrder(number);
    } else {
      if (Get.isRegistered<DashboardController>()) {
        Get.find<DashboardController>().fetchDashboardData();
      }
      await _refreshHistory();
    }
  }

  Future<void> _refreshHistory() async {
    final ok = await refreshOrderHistory();
    if (!_closed) _historyFailed.value = !ok;
  }

  @override
  void onClose() {
    _closed = true;
    _client.close();
    numberController.dispose();
    amountController.dispose();
    super.onClose();
  }
}
