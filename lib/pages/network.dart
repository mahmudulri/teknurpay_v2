import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:teknurpay/controllers/change_status_controller.dart';
import 'package:teknurpay/controllers/dashboard_controller.dart';
import 'package:teknurpay/controllers/delete_sub_resellercontroller.dart';
import 'package:teknurpay/controllers/subreseller_details_controller.dart';
import 'package:teknurpay/global_controller/languages_controller.dart';
import 'package:teknurpay/global_controller/page_controller.dart';
import 'package:teknurpay/screens/add_new_user.dart';
import 'package:teknurpay/screens/change_balance.dart';
import 'package:teknurpay/screens/set_password.dart';
import 'package:teknurpay/utils/colors.dart';
import 'package:teknurpay/widgets/bottomsheet.dart';
import '../controllers/commission_group_controller.dart';
import '../controllers/set_commission_group_controller.dart';
import '../controllers/sub_reseller_controller.dart';
import '../global_controller/font_controller.dart';
import '../models/subreseller_details_model.dart';
import '../screens/set_subreseller_pin.dart';
import '../widgets/custom_text.dart';

class Network extends StatefulWidget {
  const Network({super.key});

  @override
  State<Network> createState() => _NetworkState();
}

final Mypagecontroller mypagecontroller = Get.find();

LanguagesController languagesController = Get.find<LanguagesController>();

class _NetworkState extends State<Network> with MainTabRefresh {
  // Fields, not global variables: those would keep the controllers of the
  // previous login, and the list would not refresh any more.
  final subresellercontroller = Get.find<SubresellerController>();
  final detailsController = Get.find<SubresellerDetailsController>();
  final commissionlistController = Get.find<CommissionGroupController>();
  final deleteSubResellerController = Get.put(DeleteSubResellerController());
  final changeStatusController = Get.put(ChangeStatusController());
  final controller = Get.put(SetCommissionGroupController());

  @override
  int get tabIndex => 3;

  @override
  void onTabShownAgain() {
    subresellercontroller.fetchSubReseller(silent: true);
    commissionlistController.fetchGrouplist();
  }

  /// Only one tile is open at a time: every tile shows its figures from the
  /// same [detailsController], which holds one reseller.
  String? _expandedId;
  final Map<String, ExpansibleController> _tileControllers = {};

  void _onTileChanged(String id, bool isExpanded) {
    final previousId = _expandedId;
    if (isExpanded) {
      setState(() => _expandedId = id);
      if (previousId != null && previousId != id) {
        _tileControllers[previousId]?.collapse();
      }
      detailsController.fetchSubResellerDetails(id);
    } else if (previousId == id) {
      setState(() => _expandedId = null);
    }
  }

  @override
  void dispose() {
    for (final tileController in _tileControllers.values) {
      tileController.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.white, // Status bar background color
        statusBarIconBrightness: Brightness.dark, // For Android
        statusBarBrightness: Brightness.light, // For iOS
      ),
    );
    subresellercontroller.fetchSubReseller();
    commissionlistController.fetchGrouplist();
  }

  final box = GetStorage();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final dashboardController = Get.find<DashboardController>();
  @override
  Widget build(BuildContext context) {
    var screenHeight = MediaQuery.of(context).size.height;
    var screenWidth = MediaQuery.of(context).size.width;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      key: _scaffoldKey,
      backgroundColor: Colors.white,
      body: Container(
        height: screenHeight,
        width: screenWidth,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.only(left: 15, right: 15, top: 40),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 0),
                  child: Row(
                    children: [
                      Obx(() {
                        final profileImageUrl = dashboardController
                            .alldashboardData
                            .value
                            .data
                            ?.userInfo
                            ?.profileImageUrl;

                        if (dashboardController.isLoading.value ||
                            profileImageUrl == null ||
                            profileImageUrl.isEmpty) {
                          return Container(
                            height: 45,
                            width: 45,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                            child: Icon(
                              Icons.person,
                              color: Colors.grey,
                              size: 30,
                            ),
                          );
                        }

                        return Container(
                          height: 45,
                          width: 45,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            image: DecorationImage(
                              image: NetworkImage(profileImageUrl),
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      }),
                      Spacer(),
                      Obx(
                        () => KText(
                          text: languagesController.tr("NETWORK"),
                          fontWeight: FontWeight.bold,
                          fontSize: screenWidth * 0.045,
                          color: Colors.black,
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
                width: screenWidth,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: () {
                          mypagecontroller.changePage(
                            AddNewUser(),
                            isMainPage: false,
                          );
                        },
                        child: Container(
                          height: 50,
                          width: screenWidth,
                          child: Obx(
                            () => Container(
                              decoration: BoxDecoration(
                                color: AppColors.primaryColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.white.withOpacity(
                                              0.3,
                                            ), // উপরের দিকের হালকা সাদা
                                            Colors.transparent, // নিচে স্বচ্ছ
                                          ],
                                        ),
                                      ),
                                      child: Center(
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.add,
                                              color: Colors.white,
                                            ),
                                            SizedBox(width: 10),
                                            KText(
                                              text: languagesController.tr(
                                                "ADD_USER",
                                              ),
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 10),
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            width: 1,
                            color: Colors.grey.shade300,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                Icons.search_sharp,
                                color: Colors.grey,
                                size: screenHeight * 0.040,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Obx(
                                  () => TextField(
                                    decoration: InputDecoration(
                                      hintText: languagesController.tr(
                                        "SEARCH_BY_PHOENUMBER",
                                      ),
                                      border: InputBorder.none,
                                      hintStyle: TextStyle(
                                        color: Colors.grey,
                                        fontSize: screenWidth * 0.040,
                                        fontFamily:
                                            box.read("language").toString() ==
                                                "Fa"
                                            ? Get.find<FontController>()
                                                  .currentFont
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 10),
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            width: 1,
                            color: Colors.grey.shade300,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                Icons.search_sharp,
                                color: Colors.grey,
                                size: screenHeight * 0.040,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Obx(
                                  () => TextField(
                                    decoration: InputDecoration(
                                      hintText: languagesController.tr(
                                        "SEARCH_BY_NAME",
                                      ),
                                      border: InputBorder.none,
                                      hintStyle: TextStyle(
                                        color: Colors.grey,
                                        fontSize: screenWidth * 0.040,
                                        fontFamily:
                                            box.read("language").toString() ==
                                                "Fa"
                                            ? Get.find<FontController>()
                                                  .currentFont
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Container(
                height: 410,
                decoration: BoxDecoration(
                  color: AppColors.secondaryColor,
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
                  padding: EdgeInsets.only(top: 10),
                  child: Obx(
                    () =>
                        subresellercontroller.isLoading.value == false &&
                            subresellercontroller
                                    .allsubresellerData
                                    .value
                                    .data
                                    ?.resellers
                                    .isEmpty ==
                                true
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.people_outline,
                                  size: 48,
                                  color: Colors.grey.shade500,
                                ),
                                SizedBox(height: 8),
                                KText(
                                  text: languagesController.tr(
                                    "NO_RESELLER_FOUND",
                                  ),
                                  color: Colors.grey.shade700,
                                  fontSize: 15,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          )
                        : subresellercontroller.isLoading.value == false
                        ? Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: ListView.separated(
                              padding: EdgeInsets.all(0),
                              separatorBuilder: (context, index) {
                                return SizedBox(height: 8);
                              },
                              itemCount:
                                  subresellercontroller
                                      .allsubresellerData
                                      .value
                                      .data
                                      ?.resellers
                                      .length ??
                                  0,
                              itemBuilder: (context, index) {
                                final data = subresellercontroller
                                    .allsubresellerData
                                    .value
                                    .data!
                                    .resellers[index];
                                final tileId = data.id.toString();
                                return Material(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  child: Theme(
                                    data: Theme.of(context).copyWith(
                                      dividerColor: Colors.transparent,
                                    ),
                                    child: ExpansionTile(
                                      key: ValueKey(tileId),
                                      controller: _tileControllers.putIfAbsent(
                                        tileId,
                                        ExpansibleController.new,
                                      ),
                                      onExpansionChanged: (isExpanded) =>
                                          _onTileChanged(tileId, isExpanded),
                                      title: _ResellerHeader(
                                        name: data.contactName ?? "",
                                        phone: data.phone ?? "",
                                        imageUrl: data.profileImageUrl,
                                        isExpanded: _expandedId == tileId,
                                      ),
                                      dense: true,
                                      visualDensity: VisualDensity.compact,
                                      minTileHeight: 52,
                                      tilePadding: EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      childrenPadding: EdgeInsets.fromLTRB(
                                        10,
                                        0,
                                        10,
                                        10,
                                      ),
                                      trailing: GestureDetector(
                                        onTap: () {
                                          showDialog(
                                            context: context,
                                            builder: (context) {
                                              return AlertDialog(
                                                contentPadding: EdgeInsets.all(
                                                  0,
                                                ),
                                                content: Container(
                                                  height: 450,
                                                  width: screenWidth,
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          30,
                                                        ),
                                                  ),
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          15.0,
                                                        ),
                                                    child: Column(
                                                      children: [
                                                        GestureDetector(
                                                          onTap: () {
                                                            mypagecontroller
                                                                .changePage(
                                                                  ChangeBalance(
                                                                    subID: data
                                                                        .id
                                                                        .toString(),
                                                                  ),
                                                                  isMainPage:
                                                                      false,
                                                                );
                                                            Navigator.pop(
                                                              context,
                                                            );
                                                          },
                                                          child: Row(
                                                            children: [
                                                              Image.asset(
                                                                "assets/icons/usdicon.png",
                                                                height: 30,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              KText(
                                                                text: languagesController.tr(
                                                                  "CHANGE_BALANCE",
                                                                ),
                                                                color: Colors
                                                                    .grey
                                                                    .shade600,
                                                                fontSize:
                                                                    screenHeight *
                                                                    0.020,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        SizedBox(height: 25),
                                                        GestureDetector(
                                                          onTap: () {
                                                            mypagecontroller
                                                                .changePage(
                                                                  SetPassword(
                                                                    subID: data
                                                                        .id
                                                                        .toString(),
                                                                  ),
                                                                  isMainPage:
                                                                      false,
                                                                );
                                                            Navigator.pop(
                                                              context,
                                                            );
                                                          },
                                                          child: Row(
                                                            children: [
                                                              Image.asset(
                                                                "assets/icons/padlock.png",
                                                                height: 30,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              KText(
                                                                text: languagesController.tr(
                                                                  "SET_PASSWORD",
                                                                ),
                                                                color: Colors
                                                                    .grey
                                                                    .shade600,
                                                                fontSize:
                                                                    screenHeight *
                                                                    0.020,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        SizedBox(height: 25),
                                                        GestureDetector(
                                                          onTap: () async {
                                                            showModalBottomSheet(
                                                              context: context,
                                                              backgroundColor:
                                                                  Colors.white,
                                                              shape: RoundedRectangleBorder(
                                                                borderRadius:
                                                                    BorderRadius.vertical(
                                                                      top:
                                                                          Radius.circular(
                                                                            20,
                                                                          ),
                                                                    ),
                                                              ),
                                                              builder: (context) {
                                                                return Obx(() {
                                                                  if (commissionlistController
                                                                      .isLoading
                                                                      .value) {
                                                                    return Center(
                                                                      child:
                                                                          CircularProgressIndicator(),
                                                                    );
                                                                  }

                                                                  final groups =
                                                                      commissionlistController
                                                                          .allgrouplist
                                                                          .value
                                                                          .data
                                                                          ?.groups ??
                                                                      [];

                                                                  return ListView.builder(
                                                                    itemCount:
                                                                        groups
                                                                            .length,
                                                                    itemBuilder:
                                                                        (
                                                                          context,
                                                                          index,
                                                                        ) {
                                                                          final group =
                                                                              groups[index];
                                                                          return ListTile(
                                                                            title: Text(
                                                                              group.groupName ??
                                                                                  '',
                                                                            ),
                                                                            subtitle: Text(
                                                                              "${group.amount} ${group.commissionType == 'percentage' ? '%' : ''}",
                                                                            ),
                                                                            trailing:
                                                                                data.subResellerCommissionGroupId.toString() ==
                                                                                    group.id.toString()
                                                                                ? Icon(
                                                                                    Icons.check,
                                                                                    color: Colors.green,
                                                                                  )
                                                                                : null,
                                                                            onTap: () async {
                                                                              Navigator.pop(
                                                                                context,
                                                                              ); // বন্ধ করে দেই BottomSheet
                                                                              await controller.setgroup(
                                                                                data.id.toString(),
                                                                                group.id.toString(),
                                                                              );
                                                                            },
                                                                          );
                                                                        },
                                                                  );
                                                                });
                                                              },
                                                            );
                                                          },
                                                          child: Row(
                                                            children: [
                                                              Image.asset(
                                                                "assets/icons/discount.png",
                                                                height: 30,
                                                                color: Colors
                                                                    .green,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              KText(
                                                                text: languagesController.tr(
                                                                  "SET_COMMISSION_GROUP",
                                                                ),
                                                                color: Colors
                                                                    .grey
                                                                    .shade600,
                                                                fontSize:
                                                                    MediaQuery.of(
                                                                      context,
                                                                    ).size.height *
                                                                    0.020,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        SizedBox(height: 25),
                                                        GestureDetector(
                                                          onTap: () {
                                                            mypagecontroller.changePage(
                                                              SetSubresellerPin(
                                                                subID: data.id
                                                                    .toString(),
                                                              ),
                                                              isMainPage: false,
                                                            );
                                                            Navigator.pop(
                                                              context,
                                                            );
                                                          },
                                                          child: Row(
                                                            children: [
                                                              Image.asset(
                                                                "assets/icons/key.png",
                                                                height: 30,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              KText(
                                                                text: languagesController
                                                                    .tr(
                                                                      "SET_PIN",
                                                                    ),
                                                                color: Colors
                                                                    .grey
                                                                    .shade600,
                                                                fontSize:
                                                                    screenHeight *
                                                                    0.020,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        SizedBox(height: 25),
                                                        GestureDetector(
                                                          onTap: () {
                                                            changeStatusController
                                                                .channgestatus(
                                                                  data.id
                                                                      .toString(),
                                                                );
                                                            Navigator.pop(
                                                              context,
                                                            );
                                                          },
                                                          child: Row(
                                                            children: [
                                                              Image.asset(
                                                                data.status.toString() ==
                                                                        "1"
                                                                    ? "assets/icons/pause.png"
                                                                    : "assets/icons/active.png",
                                                                height: 30,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              KText(
                                                                text:
                                                                    data.status
                                                                            .toString() ==
                                                                        "1"
                                                                    ? languagesController.tr(
                                                                        "DEACTIVE",
                                                                      )
                                                                    : languagesController.tr(
                                                                        "ACTIVE",
                                                                      ),
                                                                color: Colors
                                                                    .grey
                                                                    .shade600,
                                                                fontSize:
                                                                    screenHeight *
                                                                    0.020,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        SizedBox(height: 25),
                                                        GestureDetector(
                                                          onTap: () {
                                                            deleteSubResellerController
                                                                .deletesub(
                                                                  data.id
                                                                      .toString(),
                                                                );
                                                            Navigator.pop(
                                                              context,
                                                            );
                                                          },
                                                          child: Row(
                                                            children: [
                                                              Image.asset(
                                                                "assets/icons/delete.png",
                                                                height: 30,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              KText(
                                                                text: languagesController
                                                                    .tr(
                                                                      "DELETE",
                                                                    ),
                                                                color: Colors
                                                                    .grey
                                                                    .shade600,
                                                                fontSize:
                                                                    screenHeight *
                                                                    0.020,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        Spacer(),
                                                        GestureDetector(
                                                          onTap: () {
                                                            Navigator.pop(
                                                              context,
                                                            );
                                                          },
                                                          child: Container(
                                                            height:
                                                                screenHeight *
                                                                0.065,
                                                            decoration: BoxDecoration(
                                                              border: Border.all(
                                                                width: 1,
                                                                color: Colors
                                                                    .grey
                                                                    .shade300,
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    8,
                                                                  ),
                                                            ),
                                                            child: Center(
                                                              child: KText(
                                                                text: languagesController
                                                                    .tr(
                                                                      "CLOSE",
                                                                    ),
                                                                color: Colors
                                                                    .black,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          );
                                        },
                                        behavior: HitTestBehavior.opaque,
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Image.asset(
                                            "assets/icons/edit.png",
                                            height: 22,
                                          ),
                                        ),
                                      ),
                                      children: [
                                        Obx(() {
                                          if (detailsController
                                              .isLoading
                                              .value) {
                                            return const SizedBox(
                                              height: 120,
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            );
                                          }
                                          final reseller = detailsController
                                              .allsubresellerDetailsData
                                              .value
                                              .data
                                              ?.reseller;
                                          if (reseller == null) {
                                            return const SizedBox.shrink();
                                          }
                                          return _ResellerStats(
                                            reseller: reseller,
                                            currency:
                                                box
                                                    .read("currency_code")
                                                    ?.toString() ??
                                                "",
                                          );
                                        }),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        : Center(child: CircularProgressIndicator()),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Collapsed row of a sub reseller: photo, name, phone and the eye icon.
class _ResellerHeader extends StatelessWidget {
  final String name;
  final String phone;
  final String? imageUrl;
  final bool isExpanded;

  const _ResellerHeader({
    required this.name,
    required this.phone,
    required this.imageUrl,
    required this.isExpanded,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    return Row(
      children: [
        Container(
          height: 36,
          width: 36,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            shape: BoxShape.circle,
            image: hasImage
                ? DecorationImage(
                    image: NetworkImage(imageUrl!),
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          child: hasImage
              ? null
              : Icon(Icons.person, size: 20, color: Colors.grey.shade700),
        ),
        const SizedBox(width: 10),
        // Takes only the space that is left, so a long name is cut with "…"
        // instead of overflowing the row.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              KText(
                text: name,
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 1),
              Text(
                phone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Image.asset(
          isExpanded
              ? "assets/icons/visible.png"
              : "assets/icons/invisible.png",
          height: 18,
        ),
      ],
    );
  }
}

/// Expanded part: today's figures, the totals below them, then the balance.
class _ResellerStats extends StatelessWidget {
  final Reseller reseller;
  final String currency;

  const _ResellerStats({required this.reseller, required this.currency});

  @override
  Widget build(BuildContext context) {
    // Obx: the labels follow a language change at once.
    return Obx(
      () => Column(
        children: [
          _row([
            _cell("TODAY_ORDER", reseller.todayOrders),
            _cell("TODAY_SALE", reseller.todaySale),
            _cell("TODAY_PROFIT", reseller.todayProfit),
          ]),
          const SizedBox(height: 6),
          _row([
            _cell("TOTAL_ORDER", reseller.totalOrders),
            _cell("TOTAL_SALE", reseller.totalSale),
            _cell("TOTAL_PROFIT", reseller.totalProfit),
          ]),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.secondaryColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: KText(
                    text: languagesController.tr("ACCOUNT_BALANCE"),
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: _amount(reseller.balance, 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(List<Widget> cells) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: cells[i]),
          ],
        ],
      ),
    );
  }

  Widget _cell(String label, dynamic value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.secondaryColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: KText(
              text: languagesController.tr(label),
              color: Colors.grey.shade700,
              fontSize: 11,
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 2),
          _amount(value, 12),
        ],
      ),
    );
  }

  /// Shrinks a long amount to fit, so no digit is ever cut off.
  Widget _amount(dynamic value, double fontSize) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        "${value ?? 0} $currency".trim(),
        maxLines: 1,
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
