import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/support_controller.dart';
import '../global_controller/languages_controller.dart';
import '../models/support_model.dart';
import '../utils/colors.dart';
import 'custom_text.dart';

/// Sheet with the support numbers: WhatsApp and call.
Future<void> showSupportContacts(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withOpacity(0.28),
    builder: (_) => const _SupportSheet(),
  );
}

class _SupportSheet extends StatelessWidget {
  const _SupportSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 4,
              width: 44,
              decoration: BoxDecoration(
                color: AppColors.fontColor.withOpacity(0.3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Container(
                  height: 40,
                  width: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primarycolor2, AppColors.primaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.support_agent_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: KText(
                    text: Get.find<LanguagesController>().tr("CONTACT_SUPPORT"),
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Flexible(
              child: SingleChildScrollView(child: SupportContacts()),
            ),
          ],
        ),
      ),
    );
  }
}

/// The support numbers, each with a WhatsApp and / or a call button.
///
/// No Get.snackbar or Get.dialog here: they open in the navigator of the
/// pages, which is below the AccountBlockedOverlay.
class SupportContacts extends StatefulWidget {
  const SupportContacts({super.key});

  @override
  State<SupportContacts> createState() => _SupportContactsState();
}

class _SupportContactsState extends State<SupportContacts> {
  final SupportController controller = SupportController.to;
  final LanguagesController languages = Get.find<LanguagesController>();

  @override
  void initState() {
    super.initState();
    controller.loadContacts();
  }

  Future<void> _open(Uri uri) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint("Support link not opened: $e");
    }
    if (!opened) _toast("LINK_OPEN_FAILED");
  }

  void _toast(String key) => Fluttertoast.showToast(
    msg: languages.tr(key),
    backgroundColor: Colors.red,
    textColor: Colors.white,
  );

  void _whatsapp(SupportContact contact) {
    final digits = contact.whatsappDigits;
    if (digits == null) {
      _toast("SUPPORT_BAD_NUMBER");
      return;
    }
    _open(Uri.https("wa.me", "/$digits"));
  }

  void _call(SupportContact contact) => _open(
    Uri(scheme: "tel", path: contact.phone.replaceAll(RegExp(r"[^0-9+]"), "")),
  );

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final contacts = controller.contacts.toList();
      if (contacts.isEmpty && controller.isLoading.value) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: AppColors.primaryColor,
            ),
          ),
        );
      }
      if (contacts.isEmpty) contacts.add(SupportController.defaultContact);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, contact) in contacts.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            _tile(contact),
          ],
        ],
      );
    });
  }

  Widget _tile(SupportContact contact) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primaryColor.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KText(
                  text: contact.title.isEmpty
                      ? languages.tr("CONTACT_SUPPORT")
                      : contact.title,
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
                if (contact.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  KText(
                    text: contact.description,
                    color: AppColors.textPrimary.withOpacity(0.65),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  contact.phone,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (contact.isWhatsapp)
            _action(
              color: const Color(0xFF25D366),
              label: "WhatsApp",
              icon: const FaIcon(
                FontAwesomeIcons.whatsapp,
                color: Colors.white,
                size: 21,
              ),
              onTap: () => _whatsapp(contact),
            ),
          if (contact.isPhone)
            _action(
              color: AppColors.primaryColor,
              label: languages.tr("CALL"),
              icon: const Icon(
                Icons.call_rounded,
                color: Colors.white,
                size: 20,
              ),
              onTap: () => _call(contact),
            ),
        ],
      ),
    );
  }

  Widget _action({
    required Color color,
    required String label,
    required Widget icon,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(height: 42, width: 42, child: Center(child: icon)),
          ),
        ),
      ),
    );
  }
}
