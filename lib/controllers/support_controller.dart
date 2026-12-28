import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../global_controller/languages_controller.dart';
import '../models/support_model.dart';
import '../services/support_service.dart';

/// Support contacts. Loaded when first needed and kept; what failed or was
/// empty is loaded again the next time.
class SupportController extends GetxController {
  static SupportController get to => Get.isRegistered<SupportController>()
      ? Get.find<SupportController>()
      : Get.put(SupportController(), permanent: true);

  /// The "Contact us" number of the app, for when the API has none.
  static const defaultContact = SupportContact(
    phone: "+93708488200",
    isWhatsapp: true,
  );

  final RxList<SupportContact> contacts = <SupportContact>[].obs;
  final RxBool isLoading = false.obs;
  bool _loaded = false;

  Worker? _langWorker;

  @override
  void onInit() {
    super.onInit();
    // Titles come from the API in the selected language.
    _langWorker = ever(Get.find<LanguagesController>().languageIso, (_) {
      if (!_loaded) return;
      _loaded = false;
      loadContacts();
    });
  }

  @override
  void onClose() {
    _langWorker?.dispose();
    super.onClose();
  }

  Future<void> loadContacts() async {
    if (_loaded || isLoading.value) return;
    isLoading.value = true;
    try {
      contacts.assignAll(await SupportApi().fetchContacts());
      _loaded = contacts.isNotEmpty;
    } catch (e) {
      debugPrint("Support contacts error: $e");
    } finally {
      isLoading.value = false;
    }
  }
}
