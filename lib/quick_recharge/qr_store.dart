import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:home_widget/home_widget.dart';

/// The widget's last recharge.
class QrLastRecharge {
  const QrLastRecharge({
    required this.number,
    required this.amount,
    required this.status,
    required this.time,
    required this.orderId,
    required this.isFinal,
  });

  final String number;
  final String amount;
  final String status;
  final DateTime time;
  final String? orderId;

  /// Confirmed or rejected: no need to look it up again.
  final bool isFinal;
}

/// Storage for the Quick Recharge home widget and its popup.
///
/// Everything lives in the home_widget SharedPreferences, never in the app's
/// GetStorage file: the popup runs in its own Flutter engine, and two engines
/// writing the same GetStorage file would overwrite each other's data.
/// SharedPreferences is shared safely by both engines of the app process.
/// All values are stored as strings.
class QrStore {
  QrStore._();

  static const String androidProvider =
      'com.teknurpayapp.woosat.QuickRechargeWidgetProvider';

  // Settings (written by the app's Settings page).
  static const _theme = 'qr_theme';
  static const _pinHash = 'qr_pin_hash';
  static const _pinSalt = 'qr_pin_salt';
  static const _minAmount = 'qr_min_amount';
  static const _requirePin = 'qr_require_pin';

  // PIN attempts (written by the popup).
  static const _pinFails = 'qr_pin_fails';
  static const _pinLockUntil = 'qr_pin_lock_until';

  // Shown on the widget.
  static const _balance = 'qr_balance';
  static const _currency = 'qr_currency';
  static const _lastNumber = 'qr_last_number';
  static const _lastAmount = 'qr_last_amount';
  static const _lastOperator = 'qr_last_operator';
  static const _lastStatus = 'qr_last_status';
  static const _lastTime = 'qr_last_time';
  static const _lastOrderId = 'qr_last_order_id';
  static const _lastFinal = 'qr_last_final';
  static const _syncTime = 'qr_sync_time';
  static const _state = 'qr_state';
  static const _stateTime = 'qr_state_time';

  // Blocking lock written by older versions; only cleared now.
  static const _legacyPending = 'qr_pending';


  // Cached operator list for instant logo matching.
  static const _companies = 'qr_companies';

  static const statusSuccess = 'success';
  static const statusPending = 'pending';
  static const statusFailed = 'failed';

  /// The operator is working on the order (from history). Still open.
  static const statusProcessing = 'processing';

  /// The order was created but the operator rejected it (from history).
  static const statusRejected = 'rejected';

  static Future<String?> _get(String key) async {
    try {
      final value = await HomeWidget.getWidgetData<String>(key);
      return (value == null || value.isEmpty) ? null : value;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _set(String key, String? value) async {
    try {
      await HomeWidget.saveWidgetData<String>(key, value ?? '');
    } catch (_) {}
  }

  /// Redraws every placed widget. Safe to call when none is placed.
  static Future<void> refreshWidget() async {
    try {
      await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
    } catch (_) {}
  }

  // ---------------------------------------------------------------- theme

  static Future<String> theme() async => await _get(_theme) ?? 'light';

  static Future<void> setTheme(String id) async {
    await _set(_theme, id);
    await refreshWidget();
  }

  // ------------------------------------------------------ minimum amount

  /// Settings → "Minimum 30 AFN" (on by default). When off, the widget
  /// accepts any amount from 1.
  static Future<bool> minAmountEnforced() async =>
      await _get(_minAmount) != '0';

  static Future<void> setMinAmountEnforced(bool enforced) =>
      _set(_minAmount, enforced ? '1' : '0');

  // ------------------------------------------------------------------ PIN

  /// Settings → "Require PIN" (on by default). When off, the widget
  /// recharges without asking for the PIN.
  static Future<bool> requirePin() async => await _get(_requirePin) != '0';

  static Future<void> setRequirePin(bool required) =>
      _set(_requirePin, required ? '1' : '0');

  static Future<bool> hasPin() async => await _get(_pinHash) != null;

  static String _hash(String pin, String salt) {
    // Iterated so a copied preferences file is slow to brute-force.
    List<int> digest = utf8.encode('$salt:$pin');
    for (var i = 0; i < 20000; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64Encode(digest);
  }

  static Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt = base64Encode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    await _set(_pinSalt, salt);
    await _set(_pinHash, _hash(pin, salt));
    await _set(_pinFails, null);
    await _set(_pinLockUntil, null);
  }

  static Future<bool> verifyPin(String pin) async {
    final salt = await _get(_pinSalt);
    final hash = await _get(_pinHash);
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  static Future<void> removePin() async {
    await _set(_pinHash, null);
    await _set(_pinSalt, null);
    await _set(_pinFails, null);
    await _set(_pinLockUntil, null);
  }

  /// Seconds left before another PIN attempt is allowed; 0 when unlocked.
  static Future<int> pinLockSeconds() async {
    final until = int.tryParse(await _get(_pinLockUntil) ?? '') ?? 0;
    final left = until - DateTime.now().millisecondsSinceEpoch;
    return left > 0 ? (left / 1000).ceil() : 0;
  }

  /// Records a wrong PIN; the 3rd in a row locks attempts for 60 seconds.
  static Future<void> recordPinFailure() async {
    final fails = (int.tryParse(await _get(_pinFails) ?? '') ?? 0) + 1;
    if (fails >= 3) {
      final until = DateTime.now().add(const Duration(seconds: 60));
      await _set(_pinLockUntil, '${until.millisecondsSinceEpoch}');
      await _set(_pinFails, null);
    } else {
      await _set(_pinFails, '$fails');
    }
  }

  static Future<void> clearPinFailures() async {
    await _set(_pinFails, null);
    await _set(_pinLockUntil, null);
  }

  // -------------------------------------------------------------- balance

  static Future<void> setBalance(String balance, String currency) async {
    await _set(_balance, balance);
    await _set(_currency, currency);
  }

  static Future<String?> balance() => _get(_balance);
  static Future<String?> currency() => _get(_currency);

  // -------------------------------------------------------- last recharge

  static Future<void> saveResult({
    required String number,
    required String amount,
    required String operatorName,
    required String status,
    String? orderId,
  }) async {
    final now = '${DateTime.now().millisecondsSinceEpoch}';
    await _set(_lastNumber, number);
    await _set(_lastAmount, amount);
    await _set(_lastOperator, operatorName);
    await _set(_lastStatus, status);
    await _set(_lastTime, now);
    await _set(_lastOrderId, orderId);
    // A rejected submission is final; anything else is checked against the
    // order history until the operator confirms or rejects it.
    await _set(_lastFinal, status == statusFailed ? '1' : null);
    await _set(_state, 'result');
    await _set(_stateTime, now);
    await refreshWidget();
  }

  /// The widget's last recharge, or null when there is none.
  static Future<QrLastRecharge?> lastRecharge() async {
    final number = await _get(_lastNumber);
    if (number == null) return null;
    return QrLastRecharge(
      number: number,
      amount: await _get(_lastAmount) ?? '',
      status: await _get(_lastStatus) ?? '',
      time: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(await _get(_lastTime) ?? '') ?? 0,
      ),
      orderId: await _get(_lastOrderId),
      isFinal: await _get(_lastFinal) == '1',
    );
  }

  /// Status found in the order history for the last recharge.
  static Future<void> updateLastStatus(
    String status, {
    required bool isFinal,
    String? orderId,
  }) async {
    await _set(_lastStatus, status);
    await _set(_lastFinal, isFinal ? '1' : null);
    if (orderId != null) await _set(_lastOrderId, orderId);
  }

  /// When the order history was last checked (limits background checks).
  static Future<void> markSynced() =>
      _set(_syncTime, '${DateTime.now().millisecondsSinceEpoch}');

  /// Back to the idle widget (the last recharge stays on its bottom line).
  static Future<void> showIdle() async {
    await _set(_state, 'idle');
    await refreshWidget();
  }

  // ------------------------------------------------------- legacy lock

  /// Removes the blocking lock saved by older versions of the popup.
  static Future<void> clearLegacyLock() => _set(_legacyPending, null);

  // ------------------------------------------------------------ companies

  static Future<List<Map<String, dynamic>>> cachedCompanies() async {
    final raw = await _get(_companies);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> cacheCompanies(List<Map<String, dynamic>> list) =>
      _set(_companies, jsonEncode(list));

  // -------------------------------------------------------------- labels

  /// Saves the widget's texts in the app language (the native widget cannot
  /// read the app's translation files).
  static Future<void> saveLabels(Map<String, String> labels) async {
    for (final entry in labels.entries) {
      await _set('qr_l_${entry.key}', entry.value);
    }
  }

  /// Called on logout: the PIN and history belong to the signed-out account.
  static Future<void> clearAccountData() async {
    await removePin();
    for (final key in [
      _balance,
      _currency,
      _lastNumber,
      _lastAmount,
      _lastOperator,
      _lastStatus,
      _lastTime,
      _lastOrderId,
      _lastFinal,
      _syncTime,
      _legacyPending,
      'qr_recent',
      _companies,
    ]) {
      await _set(key, null);
    }
    await _set(_state, 'idle');
    await refreshWidget();
  }
}
