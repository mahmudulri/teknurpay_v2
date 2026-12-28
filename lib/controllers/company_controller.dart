import 'package:get/get.dart';
import '../global_controller/languages_controller.dart';
import '../models/companies_model.dart';
import '../services/company_service.dart';

class CompanyController extends GetxController {
  Worker? _langWorker;

  @override
  void onInit() {
    super.onInit();
    // Company names come in the selected language: reload what was loaded.
    _langWorker = reloadOnLanguageChange(() {
      if (allcompanies.value.data != null) fetchCompany();
    });
  }

  @override
  void onClose() {
    _langWorker?.dispose();
    super.onClose();
  }

  var isLoading = false.obs;
  var allcompanies = CompaniesModel().obs;

  var matchedCompany = Rxn<Company>();

  void fetchCompany() async {
    try {
      isLoading(true);
      final value = await CompaniesApi().fetchcompanies();
      allcompanies.value = value;
    } catch (e) {
      print('Error fetching companies: ${e.toString()}');
    } finally {
      isLoading(false);
    }
  }

  void matchCompanyByPhoneNumber(String input) {
    final cleaned = input.replaceAll(RegExp(r'\D'), ''); // Remove any non-digit
    if (cleaned.isEmpty) {
      matchedCompany.value = null;
      return;
    }

    // Start from longest prefixes (e.g. 4 digits → 3 → 2)
    final companyList = allcompanies.value.data?.companies ?? [];

    for (final company in companyList) {
      for (final code in company.companyCodes ?? []) {
        final prefix = code.reservedDigit ?? '';
        if (prefix.isNotEmpty && cleaned.startsWith(prefix)) {
          matchedCompany.value = company;
          return;
        }
      }
    }

    matchedCompany.value = null; // No match found
  }
}
