import 'package:get/get.dart';
import 'package:teknurpay/models/orders_list_model.dart';
import 'package:teknurpay/services/order_list_service.dart';

class OrderlistController extends GetxController {
  OrderlistController({Future<OrderListModel> Function(int)? fetchPage})
    : _fetchPage = fetchPage ?? OrderListApi().fetchorderList;
  final Future<OrderListModel> Function(int) _fetchPage;
  String filterDate = 'order_status=0';
  String orderstatus = '';
  int initialpage = 1;
  final RxList finalList = <Order>[].obs;
  final isLoading = false.obs;
  final allorderlist = OrderListModel().obs;
  int _request = 0;

  /// With [silent] the list on the screen stays there until the new one comes.
  Future<bool> fetchOrderlistdata({
    bool reset = false,
    bool silent = false,
  }) async {
    final request = ++_request;
    final page = reset ? 1 : initialpage;
    if (!silent || allorderlist.value.data == null) isLoading.value = true;
    try {
      final result = await _fetchPage(page);
      if (request != _request || result.success == false || result.data == null)
        return false;
      allorderlist.value = result;
      initialpage = page;
      if (page == 1) {
        finalList.assignAll(result.data!.orders);
      } else {
        final ids = finalList.map((order) => order.id).toSet();
        finalList.addAll(
          result.data!.orders.where((order) => !ids.contains(order.id)),
        );
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (request == _request) isLoading.value = false;
    }
  }
}
