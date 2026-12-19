import 'package:get/get.dart';
import 'package:teknurpay/models/custom_history_model.dart';
import 'package:teknurpay/services/custom_recharge_history_service.dart';

class CustomHistoryController extends GetxController {
  CustomHistoryController({Future<CustomHistoryModel> Function(int)? fetchPage})
    : _fetchPage = fetchPage ?? CustomRechargeHistoryApi().fetchcustomhistory;

  final Future<CustomHistoryModel> Function(int) _fetchPage;
  final RxList<Order> finalList = <Order>[].obs;
  int initialpage = 1;
  final isLoading = false.obs;
  final allorderlist = CustomHistoryModel().obs;
  int _request = 0;

  Future<bool> fetchHistory({bool reset = false, bool loadMore = false}) async {
    final request = ++_request;
    final page = reset ? 1 : (loadMore ? initialpage + 1 : initialpage);
    isLoading.value = true;
    try {
      final history = await _fetchPage(page);
      if (request != _request) return false;
      if (history.success == false || history.data == null) return false;
      allorderlist.value = history;
      initialpage = page;
      if (page == 1) {
        finalList.assignAll(history.data!.orders);
      } else {
        final ids = finalList.map((order) => order.id).toSet();
        finalList.addAll(
          history.data!.orders.where((order) => !ids.contains(order.id)),
        );
      }
      return true;
    } catch (_) {
      return false; // Keep existing orders if refresh fails.
    } finally {
      if (request == _request) isLoading.value = false;
    }
  }
}
