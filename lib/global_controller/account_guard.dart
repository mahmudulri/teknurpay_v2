import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../helpers/api_client.dart' as http;
import '../helpers/api_headers.dart';
import '../utils/api_endpoints.dart';

/// Blocks the app while the account is deactivated.
///
/// The backend answers every API of a deactivated account with 403,
/// `errors: "Deactivated"` and a `message`. All the calls go through
/// helpers/api_client.dart, which shows each response to [inspect]; the
/// AccountBlockedOverlay then covers the app until the account is active
/// again ([refreshStatus]) or the user logs out ([unblock]).
class AccountGuard extends GetxController with WidgetsBindingObserver {
  static AccountGuard get to => Get.isRegistered<AccountGuard>()
      ? Get.find<AccountGuard>()
      : Get.put(AccountGuard(), permanent: true);

  final RxBool isBlocked = false.obs;

  /// The title and the text of the server.
  final RxString status = ''.obs;
  final RxString message = ''.obs;

  /// [refreshStatus] is running / got no answer about the account.
  final RxBool isChecking = false.obs;
  final RxBool checkFailed = false.obs;

  /// Changes when a blocked account is active again: the main pages are then
  /// built anew, because their requests were refused meanwhile.
  final RxInt reloads = 0.obs;

  /// The navigator of the AccountBlockedOverlay.
  final overlayNavigator = GlobalKey<NavigatorState>();

  bool _confirming = false;

  static Uri get _dashboardUrl =>
      Uri.parse(ApiEndPoints.baseUrl + ApiEndPoints.otherendpoints.dashboard);

  @override
  void onInit() {
    super.onInit();
    // Before the app's own observer (see main), so that the
    // back button does nothing behind the overlay.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  /// While blocked the back button only closes the support sheet.
  @override
  Future<bool> didPopRoute() async {
    if (!isBlocked.value) return false;
    await overlayNavigator.currentState?.maybePop();
    return true;
  }

  /// Looks at a response of any API.
  void inspect(http.Response response) {
    if (response.statusCode != 403) return;
    final request = response.request;
    if (request == null || !_isOfCurrentUser(request)) return;

    final body = _jsonOf(response);
    if (body == null) return; // e.g. the error page of a proxy
    final errors = body['errors'] is String ? body['errors'] as String : '';

    // The dashboard needs no permission of its own: refused there means that
    // the account is blocked, in whatever language the server says it.
    final isDashboard = request.url.path == _dashboardUrl.path;
    if (isDashboard || errors.trim().toLowerCase() == 'deactivated') {
      _block(errors, body['message']?.toString() ?? '');
    } else {
      _confirm();
    }
  }

  void _block(String newStatus, String newMessage) {
    status.value = newStatus.trim();
    message.value = newMessage.trim();
    if (!isBlocked.value) {
      checkFailed.value = false;
      FocusManager.instance.primaryFocus?.unfocus();
      isBlocked.value = true;
    }
  }

  /// Some other 403, perhaps only a missing permission: ask the dashboard,
  /// whose answer comes back through [inspect].
  Future<void> _confirm() async {
    if (_confirming || isBlocked.value) return;
    _confirming = true;
    try {
      await _askDashboard();
    } catch (_) {
      // Unknown: the next refused request asks again.
    } finally {
      _confirming = false;
    }
  }

  /// The refresh button: opens the app if the account is active again.
  Future<void> refreshStatus() async {
    if (isChecking.value) return;
    isChecking.value = true;
    checkFailed.value = false;
    try {
      final response = await _askDashboard();
      if (response.statusCode == 200) {
        unblock();
        reloads.value++;
      } else if (response.statusCode != 403) {
        checkFailed.value = true;
      }
    } catch (e) {
      debugPrint('Account check failed: $e');
      checkFailed.value = true;
    } finally {
      isChecking.value = false;
    }
  }

  /// Also after logging out: the block belongs to the old account.
  void unblock() {
    isBlocked.value = false;
    checkFailed.value = false;
    status.value = '';
    message.value = '';
  }

  Future<http.Response> _askDashboard() => http
      .get(_dashboardUrl, headers: ApiHeaders.authenticated())
      .timeout(const Duration(seconds: 20));

  /// Not for the public APIs, nor for a late answer to a user who has logged
  /// out meanwhile.
  bool _isOfCurrentUser(http.BaseRequest request) {
    final token = GetStorage().read('userToken')?.toString().trim() ?? '';
    return token.isNotEmpty &&
        request.headers['Authorization']?.trim() == 'Bearer $token';
  }

  Map<String, dynamic>? _jsonOf(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      return body is Map<String, dynamic> ? body : null;
    } catch (_) {
      return null;
    }
  }
}
