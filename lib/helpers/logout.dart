import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../controllers/sign_in_controller.dart';
import '../global_controller/account_guard.dart';
import '../global_controller/fcm_device_token_controller.dart';
import '../global_controller/page_controller.dart';
import '../quick_recharge/qr_store.dart';
import '../screens/sign_in_screen.dart';

/// Logs the user out and opens the sign in page.
///
/// Returns false, still signed in, when the server did not remove this
/// phone's notification token. With [force] the user is logged out anyway:
/// the server refuses that call too while the account is deactivated.
Future<bool> logoutUser({bool force = false}) async {
  var tokenDisabled = false;
  try {
    final request = Get.find<FcmDeviceTokenController>()
        .disableTokenBeforeLogout();
    tokenDisabled = await (force
        ? request.timeout(const Duration(seconds: 10))
        : request);
  } catch (e) {
    debugPrint('FCM token not disabled: $e');
  }
  debugPrint('FCM token disable result: $tokenDisabled');
  if (!tokenDisabled && !force) return false;

  await GetStorage().remove('userToken');
  // Quick Recharge PIN and widget data belong to this account.
  try {
    await QrStore.clearAccountData();
  } catch (e) {
    debugPrint('Quick Recharge data not cleared: $e');
  }

  if (Get.isRegistered<SignInController>()) {
    final signInController = Get.find<SignInController>();
    signInController.usernameController.clear();
    signInController.passwordController.clear();
  }
  // The next user starts on the home page.
  if (Get.isRegistered<Mypagecontroller>()) {
    Get.find<Mypagecontroller>().goToMainPageByIndex(0);
  }

  Get.offAll(() => SignInScreen());
  AccountGuard.to.unblock();
  return true;
}
