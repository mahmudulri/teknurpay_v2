import 'package:teknurpay/controllers/currency_controller.dart';
import 'package:teknurpay/widgets/custom_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/widgets/bottomsheet.dart';
import 'package:teknurpay/controllers/custom_history_controller.dart';
import 'package:teknurpay/controllers/custom_recharge_controller.dart';
import 'package:teknurpay/global_controller/languages_controller.dart';
import 'package:teknurpay/global_controller/page_controller.dart';
import 'package:teknurpay/utils/colors.dart';
import '../controllers/company_controller.dart';
import '../controllers/conversation_controller.dart';
import '../controllers/recharge_config_controller.dart';
import '../global_controller/afghan_recharge_controller.dart';
import '../helpers/order_status.dart';
import '../models/custom_history_model.dart' show Order;
import '../widgets/button.dart';

class CreditTransfer extends StatefulWidget {
  CreditTransfer({super.key});

  @override
  State<CreditTransfer> createState() => _CreditTransferState();
}

class _CreditTransferState extends State<CreditTransfer> {
  final customhistoryController = Get.find<CustomHistoryController>();

  LanguagesController languagesController = Get.find<LanguagesController>();
  final CurrencyController currencyController = Get.find<CurrencyController>();

  CustomRechargeController customRechargeController = Get.put(
    CustomRechargeController(),
  );

  final box = GetStorage();

  final FocusNode _focusNode = FocusNode();

  /// Only one order of the history is open at a time, known by its id: its
  /// place in the list changes when a new order comes.
  String? _expandedId;
  final Map<String, ExpansibleController> _tileControllers = {};
  bool _isLoadingMore = false;

  final ScrollController scrollController = ScrollController();

  final companyController = Get.find<CompanyController>();

  ConversationController conversationController = Get.put(
    ConversationController(),
  );

  final AfghanRechargeController controller =
      Get.find<AfghanRechargeController>();

  final RechargeConfigController configController =
      Get.find<RechargeConfigController>();

  Future<void> refresh() async {
    await customhistoryController.fetchHistory(reset: true);
    _loadMoreAfterLayout();
  }

  void _onTileChanged(String id, bool isExpanded) {
    final previousId = _expandedId;
    if (isExpanded) {
      setState(() => _expandedId = id);
      if (previousId != null && previousId != id) {
        _tileControllers[previousId]?.collapse();
      }
    } else if (previousId == id) {
      setState(() => _expandedId = null);
    }
  }

  /// Infinite scroll: the next page, shortly before the end of the list.
  Future<void> _loadMore() async {
    if (_isLoadingMore ||
        !mounted ||
        !scrollController.hasClients ||
        customhistoryController.isLoading.value) {
      return;
    }
    final totalPages =
        customhistoryController
            .allorderlist
            .value
            .payload
            ?.pagination
            ?.totalPages ??
        0;
    if (scrollController.position.extentAfter >= 100 ||
        customhistoryController.initialpage >= totalPages) {
      return;
    }

    setState(() => _isLoadingMore = true);
    final loaded = await customhistoryController.fetchHistory(loadMore: true);
    if (!mounted) return;
    setState(() => _isLoadingMore = false);
    // After a failure the next scroll tries again.
    if (loaded) _loadMoreAfterLayout();
  }

  /// For a page too short to fill the screen, which cannot be scrolled.
  void _loadMoreAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void initState() {
    super.initState();
    configController.fetchrechargeConfig();
    controller.reset();
    conversationController.resetConversion();
    customRechargeController.amountController.clear();
    customRechargeController.amountError.value = '';
    customRechargeController.numberController.clear();
    companyController.matchedCompany.value = null;

    currencyController.fetchCurrencyList();

    refresh();
    scrollController.addListener(_loadMore);

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.white, // Status bar background color
        statusBarIconBrightness: Brightness.dark, // For Android
        statusBarBrightness: Brightness.light, // For iOS
      ),
    );

    customRechargeController.numberController.addListener(_matchCompany);
  }

  void _matchCompany() {
    companyController.matchCompanyByPhoneNumber(
      customRechargeController.numberController.text,
    );
  }

  @override
  void dispose() {
    customRechargeController.numberController.removeListener(_matchCompany);
    scrollController.dispose();
    for (final tileController in _tileControllers.values) {
      tileController.dispose();
    }
    _focusNode.dispose();
    super.dispose();
  }

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final Mypagecontroller mypagecontroller = Get.find();
  @override
  Widget build(BuildContext context) {
    var screenHeight = MediaQuery.of(context).size.height;
    var screenWidth = MediaQuery.of(context).size.width;
    // ignore: deprecated_member_use
    return SafeArea(
      child: Scaffold(
        backgroundColor: Colors.white,
        resizeToAvoidBottomInset: false,
        key: _scaffoldKey,
        body: Container(
          height: screenHeight,
          width: screenWidth,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.only(left: 15, right: 15, top: 10),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 0),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            mypagecontroller.goBack();
                          },
                          child: Container(
                            height: 40,
                            width: 40,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Image.asset(
                              "assets/icons/backicon.png",
                              height: 40,
                            ),
                          ),
                        ),
                        Spacer(),
                        Obx(
                          () => Text(
                            languagesController.tr("AFGHANISTAN_RECHARGE"),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: screenWidth * 0.045,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        Spacer(),
                        GestureDetector(
                          onTap: () {
                            CustomFullScreenSheet.show(context);
                          },
                          child: Image.asset(
                            "assets/icons/drawericon.png",
                            height: 40,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: 10),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 15),
                child: Container(
                  width: screenWidth,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        spreadRadius: 2,
                        blurRadius: 2,
                        offset: Offset(0, 0),
                      ),
                    ],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(12.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              height: 40,
                              width: 70,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: Colors.grey,
                                image: DecorationImage(
                                  fit: BoxFit.cover,
                                  image: AssetImage(
                                    "assets/images/afnflag.jpg",
                                  ),
                                ),
                              ),
                            ),
                            // Container(
                            //   height: 40,
                            //   width: 70,
                            //   decoration: BoxDecoration(
                            //     borderRadius: BorderRadius.circular(10),
                            //     color: Colors.grey,
                            //     image: DecorationImage(
                            //       fit: BoxFit.cover,
                            //       image: NetworkImage(
                            //         countryListController.flagimageurl
                            //             .toString(),
                            //       ),
                            //     ),
                            //   ),
                            // ),
                          ],
                        ),
                        SizedBox(height: 10),
                        Container(
                          height: 50,
                          decoration: BoxDecoration(
                            color: AppColors.secondaryColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              width: 1,
                              color: Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(width: 10),
                              Expanded(
                                flex: 5,
                                child: Container(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: TextField(
                                      maxLength: 10,
                                      keyboardType: TextInputType.phone,
                                      controller: customRechargeController
                                          .numberController,
                                      decoration: InputDecoration(
                                        counterText: "",
                                        border: InputBorder.none,
                                        hintText: languagesController.tr(
                                          "PHONENUMBER",
                                        ),
                                        hintStyle: TextStyle(
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Obx(() {
                                final company =
                                    companyController.matchedCompany.value;
                                return Container(
                                  width: 50,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    color: company == null
                                        ? Colors.transparent
                                        : null,
                                    image: company != null
                                        ? DecorationImage(
                                            image: NetworkImage(
                                              company.companyLogo ?? '',
                                            ),
                                            fit: BoxFit.contain,
                                          )
                                        : null,
                                  ),
                                  child: company == null
                                      ? Center(
                                          child: Icon(
                                            Icons.image_not_supported,
                                            color: Colors.white,
                                          ),
                                        )
                                      : null,
                                );
                              }),
                            ],
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          height: 50,
                          width: screenWidth,
                          decoration: BoxDecoration(
                            color: AppColors.secondaryColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              width: 1,
                              color: Colors.grey.shade300,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    keyboardType: TextInputType.phone,
                                    onChanged: (value) {
                                      controller.calculate(value);
                                      customRechargeController.validateAmount();
                                    },
                                    controller: customRechargeController
                                        .amountController,
                                    decoration: InputDecoration(
                                      border: InputBorder.none,
                                      hintText: languagesController.tr(
                                        "AMOUNT",
                                      ),
                                      hintStyle: TextStyle(
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                ),
                                KText(
                                  text: "AFN",
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ],
                            ),
                          ),
                        ),

                        Obx(
                          () =>
                              customRechargeController.amountError.value.isEmpty
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    customRechargeController.amountError.value,
                                    style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                        ),

                        // Obx(
                        //   () => Row(
                        //     mainAxisAlignment: MainAxisAlignment.center,
                        //     children: [
                        //       Text(
                        //         "${controller.convertedAmount.value.toStringAsFixed(2)} " +
                        //             "${controller.box.read("currency_symbol")}",
                        //       ),
                        //     ],
                        //   ),
                        // ),
                        SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          height: 80,
                          child: Obx(() {
                            return Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              child: Row(
                                children: [
                                  // Buying Price
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {},
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: AppColors.primaryColor,
                                            width: 1.5,
                                          ),
                                        ),
                                        padding: EdgeInsets.all(10),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Container(
                                                  padding: EdgeInsets.all(4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.orange[100],
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Icon(
                                                    Icons
                                                        .arrow_downward_rounded,
                                                    size: 12,
                                                    color: Colors.orange[700],
                                                  ),
                                                ),
                                                SizedBox(width: 6),
                                                Text(
                                                  languagesController.tr(
                                                    "BUYING",
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.orange[700],
                                                    fontWeight: FontWeight.w600,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                                SizedBox(width: 4),
                                                Text(
                                                  "${box.read("currency_symbol")}",
                                                  style: TextStyle(
                                                    fontSize: 7,
                                                    color: Colors.orange[400],
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),

                                            Text(
                                              controller.buyingPrice.value
                                                  .toStringAsFixed(2),
                                              style: TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.orange[800],
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  SizedBox(width: 12),

                                  // Selling Price
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AppColors.primaryColor,
                                          width: 1.5,
                                        ),
                                      ),
                                      padding: EdgeInsets.all(10),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Container(
                                                padding: EdgeInsets.all(4),
                                                decoration: BoxDecoration(
                                                  color: Colors.green[100],
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Icon(
                                                  Icons.arrow_upward_rounded,
                                                  size: 12,
                                                  color: Colors.green[700],
                                                ),
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                languagesController.tr(
                                                  "SELLING",
                                                ),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.green[700],
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                              SizedBox(width: 4),
                                              Text(
                                                "${box.read("currency_symbol")}",
                                                style: TextStyle(
                                                  fontSize: 7,
                                                  color: Colors.green[400],
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),

                                          Text(
                                            controller.sellingPrice.value
                                                .toStringAsFixed(2),
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.green[800],
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),

                        SizedBox(height: 10),

                        Obx(
                          () => DefaultButton1(
                            isLoading: customRechargeController.isLoading.value,
                            height: 50,
                            width: screenWidth,
                            buttonName: languagesController.tr(
                              'SEND_TO_DESTINATION',
                            ),
                            onpressed: customRechargeController.isLoading.value
                                ? null
                                : () {
                                    if (customRechargeController
                                        .numberController
                                        .text
                                        .trim()
                                        .isEmpty) {
                                      Fluttertoast.showToast(
                                        msg: languagesController.tr(
                                          'ENTER_REQUIRED_DATA',
                                        ),
                                      );
                                      return;
                                    }
                                    customRechargeController.confirmOrder(
                                      context,
                                    );
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: 8),

              // Container(
              //   height: 60,
              //   width: screenWidth,
              //   child: Row(
              //     children: [
              //       /// AFN Input
              //       Expanded(
              //         flex: 1,
              //         child: TextField(
              //           keyboardType: TextInputType.number,
              //           decoration: const InputDecoration(
              //             hintText: "AFN Amount",
              //           ),
              //           onChanged: controller.calculate,
              //         ),
              //       ),

              //       /// Converted Result
              //       Expanded(
              //         flex: 1,
              //         child: Obx(
              //           () => Text(
              //             "${controller.convertedAmount.value.toStringAsFixed(2)} "
              //             "${controller.box.read("currency_symbol")}",
              //             textAlign: TextAlign.end,
              //             style: const TextStyle(
              //               fontSize: 16,
              //               fontWeight: FontWeight.bold,
              //             ),
              //           ),
              //         ),
              //       ),
              //     ],
              //   ),
              // ),
              // Column(
              //   crossAxisAlignment: CrossAxisAlignment.end,
              //   children: [
              //     Obx(
              //       () => Text(
              //         "Converted: ${controller.convertedAmount.value.toStringAsFixed(2)} TMN",
              //       ),
              //     ),

              //     Obx(
              //       () => Text(
              //         "Buying: ${controller.buyingPrice.value.toStringAsFixed(2)} TMN",
              //         style: const TextStyle(color: Colors.green),
              //       ),
              //     ),

              //     Obx(
              //       () => Text(
              //         "Selling: ${controller.sellingPrice.value.toStringAsFixed(2)} TMN",
              //         style: const TextStyle(color: Colors.red),
              //       ),
              //     ),
              //   ],
              // ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: 15, right: 15),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.secondaryColor,

                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 10, left: 10, right: 10),
                        child: Obx(_buildHistory),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistory() {
    final orders = customhistoryController.finalList.toList();

    if (orders.isEmpty) {
      return customhistoryController.isLoading.value
          ? CircularProgressIndicator(color: AppColors.primaryColor)
          : KText(
              text: languagesController.tr("NO_DATA_FOUND"),
              color: Colors.grey.shade700,
            );
    }

    // The same list also while loading: another one would start at the top
    // again, with all its orders closed.
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        controller: scrollController,
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        itemCount: orders.length + (_isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == orders.length) {
            return Padding(
              padding: const EdgeInsets.all(10),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primaryColor),
              ),
            );
          }
          return _buildOrder(orders[index]);
        },
      ),
    );
  }

  Widget _buildOrder(Order data) {
    final id = data.id.toString();
    final company = data.bundle?.service?.company;
    final logo = company?.companyLogo ?? '';
    final createdAt = data.createdAt;

    return Card(
      key: ValueKey(id),
      margin: const EdgeInsets.only(bottom: 5),
      elevation: 0,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ExpansionTile(
        controller: _tileControllers.putIfAbsent(id, ExpansibleController.new),
        onExpansionChanged: (isExpanded) => _onTileChanged(id, isExpanded),
        tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        childrenPadding: const EdgeInsets.all(8),
        title: Row(
          children: [
            Container(
              height: 45,
              width: 45,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                image: logo.isEmpty
                    ? null
                    : DecorationImage(
                        image: NetworkImage(logo),
                        fit: BoxFit.fill,
                      ),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.bundle?.bundleTitle ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    data.rechargebleAccount ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        // Only a picture: the tap belongs to the whole tile.
        trailing: AnimatedRotation(
          turns: _expandedId == id ? 0.5 : 0,
          duration: const Duration(milliseconds: 200),
          child: const FaIcon(
            FontAwesomeIcons.chevronDown,
            size: 18,
            color: AppColors.primaryColor,
          ),
        ),
        children: [
          _buildOrderRow(
            "TRANSFER_STATUS",
            languagesController.tr(switch (OrderStatus.parse(data.status)) {
              OrderStatus.confirmed => "SUCCESS",
              final status => status.labelKey,
            }),
          ),
          _buildOrderRow(
            "AMOUNT",
            "${data.bundle?.amount ?? ''} ${box.read("currency_code") ?? ''}",
          ),
          _buildOrderRow(
            "DATE",
            createdAt == null
                ? '-'
                : DateFormat('yyyy-MM-dd').format(createdAt),
          ),
          _buildOrderRow(
            "TIME",
            createdAt == null ? '-' : DateFormat('hh:mm a').format(createdAt),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          KText(text: languagesController.tr(label), fontSize: 14),
          KText(text: value, fontSize: 14, fontWeight: FontWeight.w500),
        ],
      ),
    );
  }
}
