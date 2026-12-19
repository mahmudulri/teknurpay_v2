import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/services/country_list_service.dart';

import '../global_controller/languages_controller.dart';
import '../models/country_list_model.dart';

class CountryListController extends GetxController {
  final GetStorage box = GetStorage();

  final RxBool isLoading = false.obs;

  final RxList<Country> finalCountryList = <Country>[].obs;

  final RxList<String> countrycodelist = <String>[].obs;

  final RxString flagimageurl = "".obs;

  final Rx<CountryListModel> allcountryListData = CountryListModel().obs;

  /// Countries for the Country Selection page, filtered by service category.
  /// Kept apart from [finalCountryList], which sign-up and home still use.
  final RxList<Country> categoryCountries = <Country>[].obs;
  final RxBool isCategoryLoading = false.obs;
  final RxBool categoryLoadFailed = false.obs;
  int _categoryRequest = 0;
  String? _lastCategoryId;
  Worker? _langWorker;

  @override
  void onInit() {
    super.onInit();
    // Country names come in the selected language: reload what was loaded.
    _langWorker = reloadOnLanguageChange(() {
      if (finalCountryList.isNotEmpty) fetchCountryData();
      final categoryId = _lastCategoryId;
      if (categoryId != null) fetchCountriesForCategory(categoryId);
    });
  }

  @override
  void onClose() {
    _langWorker?.dispose();
    super.onClose();
  }

  Future<void> fetchCountriesForCategory(String serviceCategoryId) async {
    _lastCategoryId = serviceCategoryId;
    final request = ++_categoryRequest;
    isCategoryLoading.value = true;
    categoryLoadFailed.value = false;
    categoryCountries.clear();
    try {
      final response = await CountryListApi().fetchCountriesForCategory(
        serviceCategoryId,
      );
      if (request != _categoryRequest) return;
      categoryCountries.assignAll(response.data?.countries ?? <Country>[]);
    } catch (e) {
      if (request != _categoryRequest) return;
      print("Category country list API error: $e");
      categoryLoadFailed.value = true;
    } finally {
      if (request == _categoryRequest) isCategoryLoading.value = false;
    }
  }

  Future<void> fetchCountryData() async {
    if (isLoading.value) {
      return;
    }

    try {
      isLoading.value = true;

      final CountryListModel response = await CountryListApi()
          .fetchCountryList();

      allcountryListData.value = response;

      final List<Country> countries = response.data?.countries ?? <Country>[];

      finalCountryList.assignAll(countries);

      final dynamic storedCountryId = box.read("countryID");

      Country? matchedCountry;

      for (final Country country in countries) {
        if (country.id.toString() == storedCountryId.toString()) {
          matchedCountry = country;
          break;
        }
      }

      flagimageurl.value = matchedCountry?.countryFlagImageUrl ?? "";

      countrycodelist.assignAll(
        countries
            .map((Country country) => country.countryTelecomCode ?? "")
            .toList(),
      );
    } catch (e, stackTrace) {
      print("Country list API error: $e");

      print(
        "Country list stack trace: "
        "$stackTrace",
      );

      finalCountryList.clear();
      countrycodelist.clear();
      flagimageurl.value = "";
    } finally {
      isLoading.value = false;
    }
  }
}
