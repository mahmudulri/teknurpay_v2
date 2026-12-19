import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:teknurpay/global_controller/languages_controller.dart';
import 'package:teknurpay/utils/api_endpoints.dart';
import '../services/afghan_recharge_submission.dart';
import 'dashboard_controller.dart';
import '../widgets/recharge_dialog_controls.dart';
import '../widgets/recharge_status_panel.dart';

enum _RechargeState { confirm, submitting, pending, success, failure }

abstract class RechargeSubmissionController extends GetxController {
  RechargeSubmissionController({
    LanguagesController? translations,
    GetStorage? storage,
    http.Client? client,
    String? Function()? accountId,
    this.requestTimeout = const Duration(seconds: 30),
    this.statusCheckInterval = const Duration(seconds: 4),
  }) : languagesController = translations ?? Get.find<LanguagesController>(),
       box = storage ?? GetStorage(),
       _client = client ?? http.Client(),
       _accountId = accountId;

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
  final Duration statusCheckInterval;
  final isLoading = false.obs;
  final amountError = ''.obs;
  final hasPendingOrder = false.obs;
  final isCheckingStatus = false.obs;
  final _state = _RechargeState.confirm.obs;
  final _historyFailed = false.obs;
  bool _dialogOpen = false;
  bool _closed = false;
  Timer? _statusTimer;
  int _checksRemaining = 0;
  int _pollGeneration = 0;

  // Scope persisted locks to the signed-in account, not to a screen instance.
  String? get _pendingKey {
    final id = _accountId != null
        ? _accountId()
        : Get.find<DashboardController>()
              .alldashboardData
              .value
              .data
              ?.userInfo
              ?.id;
    return id == null ? null : '${pendingStoragePrefix}_$id';
  }

  Map<String, dynamic>? get pendingOrder {
    final key = _pendingKey;
    final value = key == null ? null : box.read(key);
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  void restorePendingOrder() {
    hasPendingOrder.value = pendingOrder != null;
    if (hasPendingOrder.value &&
        !isCheckingStatus.value &&
        _statusTimer == null) {
      _startPendingChecks();
    }
  }

  bool validateAmount() {
    final valid = AfghanRechargeSubmission.validAmount(amountController.text);
    amountError.value = valid
        ? ''
        : languagesController.tr('AFGHAN_MIN_AMOUNT');
    return valid;
  }

  Future<void> confirmOrder(BuildContext context) async {
    if (_dialogOpen || isLoading.value) return;
    restorePendingOrder();
    if (!hasPendingOrder.value && !validateAmount()) return;
    if (!hasPendingOrder.value && numberController.text.trim().isEmpty) return;
    _state.value = hasPendingOrder.value
        ? _RechargeState.pending
        : _RechargeState.confirm;
    _historyFailed.value = false;
    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Obx(() {
          final state = _state.value;
          final busy = isLoading.value;
          final pending = pendingOrder;
          final statusPanel = busy || state == _RechargeState.success;
          final title = switch (state) {
            _RechargeState.submitting => 'AFGHAN_PROCESSING',
            _RechargeState.pending => 'AFGHAN_PENDING_TITLE',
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
                    ] else if (state == _RechargeState.pending) ...[
                      const Icon(
                        Icons.schedule_rounded,
                        size: 48,
                        color: Colors.blueGrey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        languagesController.tr('AFGHAN_PENDING_MESSAGE'),
                        textAlign: TextAlign.center,
                      ),
                      if (isCheckingStatus.value) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(),
                        const SizedBox(height: 8),
                        Text(
                          languagesController.tr('AFGHAN_CHECKING'),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if (pending != null) ...[
                        const SizedBox(height: 12),
                        buildOrderSummary(record: pending),
                        SelectableText(
                          '${pending["created_at"]}',
                          textAlign: TextAlign.center,
                        ),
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
                        languagesController.tr('ORDER_SUBMISSION_FAILED'),
                        textAlign: TextAlign.center,
                      )
                    else
                      buildOrderSummary(),
                    if (_historyFailed.value) ...[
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
                      if (state == _RechargeState.pending) ...[
                        FilledButton(
                          onPressed: isCheckingStatus.value
                              ? null
                              : checkPendingOrder,
                          child: Text(
                            languagesController.tr('AFGHAN_CHECK_STATUS'),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _confirmResolved(dialogContext),
                          child: Text(
                            languagesController.tr('AFGHAN_VERIFIED'),
                          ),
                        ),
                      ],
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
    if (isLoading.value || pendingOrder != null || !validateAmount()) return;
    final number = numberController.text.trim();
    if (number.isEmpty) return;
    final key = _pendingKey;
    if (key == null) {
      _state.value = _RechargeState.failure;
      return;
    }
    final body = requestBody;
    isLoading.value = true;
    submissionAccepted.value = false;
    _state.value = _RechargeState.submitting;
    final localId = const Uuid().v4();
    RechargeSubmissionResult result;
    try {
      // Persist BEFORE sending: leaving or restarting the app cannot silently retry.
      await box.write(key, {
        ...pendingDetails,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'local_id': localId,
      });
    } catch (_) {
      _state.value = _RechargeState.failure;
      isLoading.value = false;
      return; // No request was sent if the safety record could not be saved.
    }
    hasPendingOrder.value = true;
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
      // If the original POST eventually replies, it can confirm this exact
      // submission. Never infer confirmation from a similar history row.
      unawaited(
        request.then<void>((response) async {
          if (!timedOut || _closed) return;
          final record = box.read(key);
          if (record is! Map || record['local_id'] != localId) return;
          final lateResult = AfghanRechargeSubmission.classify(response);
          if (lateResult != RechargeSubmissionResult.unknown) {
            try {
              await _applyResult(lateResult, key);
            } catch (_) {
              // Keep the persisted safety lock if local reconciliation fails.
              if (!_closed) {
                _state.value = _RechargeState.pending;
                restorePendingOrder();
              }
            }
          }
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
    } catch (_) {
      result = RechargeSubmissionResult.unknown;
    }
    try {
      await _applyResult(result, key);
    } catch (_) {
      _state.value = _RechargeState.pending;
      restorePendingOrder();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _applyResult(RechargeSubmissionResult result, String key) async {
    if (_closed) return;
    switch (result) {
      case RechargeSubmissionResult.accepted:
        _stopPendingChecks();
        final details = box.read(key);
        confirmedOrderDetails = details is Map
            ? Map<String, dynamic>.from(details)
            : null;
        await box.remove(key);
        if (_closed) return;
        hasPendingOrder.value = false;
        submissionAccepted.value = true;
        onOrderAccepted();
        if (Get.isRegistered<DashboardController>()) {
          Get.find<DashboardController>().fetchDashboardData();
        }
        await _refreshHistory();
        _state.value = _RechargeState.success;
        break;
      case RechargeSubmissionResult.rejected:
        _stopPendingChecks();
        await box.remove(key);
        if (_closed) return;
        hasPendingOrder.value = false;
        submissionAccepted.value = false;
        onOrderRejected();
        _state.value = _RechargeState.failure;
        break;
      case RechargeSubmissionResult.unknown:
        _state.value = _RechargeState.pending;
        _startPendingChecks();
        break;
    }
  }

  Future<void> _refreshHistory() async {
    _historyFailed.value = !await refreshOrderHistory();
  }

  Future<void> checkPendingOrder() async {
    if (_closed || isCheckingStatus.value || !hasPendingOrder.value) return;
    isCheckingStatus.value = true;
    try {
      await _refreshHistory();
    } finally {
      isCheckingStatus.value = false;
    }
  }

  void _startPendingChecks() {
    _stopPendingChecks();
    _checksRemaining = 3;
    unawaited(_runPendingCheck(_pollGeneration));
  }

  Future<void> _runPendingCheck(int generation) async {
    if (_closed || !hasPendingOrder.value || generation != _pollGeneration)
      return;
    await checkPendingOrder();
    if (_closed ||
        !hasPendingOrder.value ||
        generation != _pollGeneration ||
        --_checksRemaining <= 0)
      return;
    _statusTimer = Timer(statusCheckInterval, () {
      _statusTimer = null;
      unawaited(_runPendingCheck(generation));
    });
  }

  void _stopPendingChecks() {
    _pollGeneration++;
    _statusTimer?.cancel();
    _statusTimer = null;
    _checksRemaining = 0;
  }

  Future<void> _confirmResolved(BuildContext context) async {
    final key = _pendingKey;
    if (key == null || isLoading.value) return;
    final resolved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(languagesController.tr('AFGHAN_VERIFIED')),
        content: Text(languagesController.tr('AFGHAN_RESOLVE_WARNING')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(languagesController.tr('CLOSE')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(languagesController.tr('CONFIRMATION')),
          ),
        ],
      ),
    );
    if (resolved != true) return;
    await box.remove(key);
    _stopPendingChecks();
    hasPendingOrder.value = false;
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  void onClose() {
    _closed = true;
    _stopPendingChecks();
    _client.close();
    numberController.dispose();
    amountController.dispose();
    super.onClose();
  }
}
