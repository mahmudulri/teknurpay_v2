import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/support_controller.dart';
import '../global_controller/account_guard.dart';
import '../global_controller/languages_controller.dart';
import '../helpers/logout.dart';
import '../utils/colors.dart';
import 'custom_text.dart';
import 'support_contacts.dart';

/// Covers the whole app, above every page and dialog, while the account is
/// deactivated. Only refreshing, logging out and contacting the support are
/// possible then.
///
/// For the `builder` of the MaterialApp.
class AccountBlockedOverlay extends StatelessWidget {
  const AccountBlockedOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final guard = AccountGuard.to;
    return Obx(() {
      final blocked = guard.isBlocked.value;
      return Stack(
        children: [
          // Always the same place in the tree, so the pages keep their state.
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: blocked,
              child: ExcludeFocus(excluding: blocked, child: child),
            ),
          ),
          if (blocked) Positioned.fill(child: _navigator(guard)),
        ],
      );
    });
  }

  /// The dialog has a navigator of its own, for the support sheet: the one of
  /// the pages is below it.
  Widget _navigator(AccountGuard guard) {
    // Its routes are not those of the app, which tell the system whether the
    // back button closes the app.
    return NotificationListener<NavigationNotification>(
      onNotification: (_) => true,
      child: HeroControllerScope.none(
        child: Navigator(
          key: guard.overlayNavigator,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            opaque: false,
            transitionDuration: Duration.zero,
            pageBuilder: (_, __, ___) => const _BlockedDialog(),
          ),
        ),
      ),
    );
  }
}

class _BlockedDialog extends StatefulWidget {
  const _BlockedDialog();

  @override
  State<_BlockedDialog> createState() => _BlockedDialogState();
}

class _BlockedDialogState extends State<_BlockedDialog> {
  final AccountGuard guard = AccountGuard.to;
  final LanguagesController languages = Get.find<LanguagesController>();

  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    // Ready when the user taps.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => SupportController.to.loadContacts(),
    );
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    try {
      await logoutUser(force: true);
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The Material takes every touch, so nothing below reacts.
    return Material(
      color: Colors.black.withOpacity(0.65),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Obx(_buildContent),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final checking = guard.isChecking.value;
    final busy = checking || _loggingOut;
    final status = guard.status.value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 72,
          width: 72,
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.10),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.block_rounded, color: Colors.red, size: 38),
        ),
        const SizedBox(height: 16),
        KText(
          text: status.isEmpty ? languages.tr("DEACTIVE") : status,
          textAlign: TextAlign.center,
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        if (guard.message.value.isNotEmpty) ...[
          const SizedBox(height: 8),
          KText(
            text: guard.message.value,
            textAlign: TextAlign.center,
            color: AppColors.textPrimary.withOpacity(0.75),
            fontSize: 14.5,
            height: 1.45,
          ),
        ],
        if (guard.checkFailed.value) ...[
          const SizedBox(height: 12),
          KText(
            text: languages.tr("SOMETHING_ERROR"),
            textAlign: TextAlign.center,
            color: Colors.red,
            fontSize: 13,
          ),
        ],
        const SizedBox(height: 22),
        _button(
          icon: Icons.refresh_rounded,
          label: languages.tr("REFRESH"),
          color: AppColors.primaryColor,
          loading: checking,
          onPressed: busy ? null : guard.refreshStatus,
        ),
        const SizedBox(height: 10),
        _button(
          icon: Icons.logout_rounded,
          label: languages.tr("LOGOUT"),
          color: Colors.red,
          loading: _loggingOut,
          onPressed: busy ? null : _logout,
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => showSupportContacts(context),
          icon: const Icon(
            Icons.support_agent_rounded,
            color: AppColors.primaryColor,
            size: 20,
          ),
          label: KText(
            text: languages.tr("CONTACTUS"),
            color: AppColors.primaryColor,
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _button({
    required IconData icon,
    required String label,
    required Color color,
    required bool loading,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: color,
          disabledBackgroundColor: color.withOpacity(0.55),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 20,
              width: 20,
              child: loading
                  ? const CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    )
                  : Icon(icon, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: KText(
                text: label,
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
