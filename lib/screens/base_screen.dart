// for exit(0)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:teknurpay/utils/colors.dart';

import '../global_controller/account_guard.dart';
import '../global_controller/languages_controller.dart';
import '../global_controller/page_controller.dart';
import 'receipts_screen.dart';

class BaseScreen extends StatefulWidget {
  @override
  _BaseScreenState createState() => _BaseScreenState();
}

class _BaseScreenState extends State<BaseScreen> {
  final Mypagecontroller mypagecontroller = Get.find<Mypagecontroller>();
  LanguagesController languagesController = Get.find<LanguagesController>();

  final List<String> namesKeys = ["HOME", "TRANSACTIONS", "ORDERS", "NETWORK"];

  final List<String> imagedata = [
    "assets/icons/home.png",
    "assets/icons/transactiontype.png",
    "assets/icons/orders.png",
    "assets/icons/network.png",
  ];

  int selectedIndex = 0;

  late final List<Worker> _workers;

  @override
  void initState() {
    super.initState();

    _workers = [
      // Reactivated account: only the page on the screen loads right away.
      ever(AccountGuard.to.reloads, (_) => mypagecontroller.closeHiddenTabs()),
      // Texts and API data of the kept pages are in the old language.
      ever(
        languagesController.languageIso,
        (_) => mypagecontroller.closeHiddenTabs(currentToo: true),
      ),
    ];

    mypagecontroller.setUpdateIndexCallback((index) {
      setState(() {
        selectedIndex = index;
      });
    });
  }

  @override
  void dispose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    super.dispose();
  }

  /// All the open pages, of which only the top one is shown.
  Widget _buildPages() {
    final mainPages = mypagecontroller.mainPages;
    final openTabs = mypagecontroller.openTabs;
    final top = mypagecontroller.pageStack.last;
    final innerPages = mypagecontroller.pageStack
        .where((page) => !mainPages.contains(page))
        .toList();
    final topTab = mainPages.indexOf(top);

    return IndexedStack(
      index: topTab >= 0 ? topTab : mainPages.length + innerPages.length - 1,
      children: [
        for (var i = 0; i < mainPages.length; i++)
          openTabs.contains(i)
              ? _StackedPage(isVisible: i == topTab, child: mainPages[i])
              : const SizedBox.shrink(),
        for (final page in innerPages)
          _StackedPage(isVisible: identical(page, top), child: page),
      ],
    );
  }

  // Future<bool> handleBackPressed() async {
  //   if (mypagecontroller.pageStack.length > 1) {
  //     mypagecontroller.goBack();
  //     return false; // just pop inner page
  //   }

  //   // root page reached → allow system to exit
  //   return true;
  // }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    return PopScope(
      canPop: false, // 🔥 খুব গুরুত্বপূর্ণ
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (mypagecontroller.pageStack.length > 1) {
          mypagecontroller.goBack();
        } else {
          SystemNavigator.pop(); // ✅ Android 15 root exit
        }
      },
      child: Obx(
        () => Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: Colors.white,
          extendBody: true,
          // A new key builds the pages anew, see AccountGuard.
          body: KeyedSubtree(
            key: ValueKey(AccountGuard.to.reloads.value),
            child: _buildPages(),
          ),
          floatingActionButton: SizedBox(
            width: 60,
            height: 60,
            child: Transform.translate(
              offset: Offset(0, 13), // y-axis - 20px bellow

              child: FloatingActionButton(
                onPressed: () {
                  mypagecontroller.changePage(
                    ReceiptsScreen(),
                    isMainPage: false,
                  );
                },
                backgroundColor: AppColors.primarycolor2,
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Icon(Icons.add, size: 32, color: Colors.white),
              ),
            ),
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
          bottomNavigationBar: SafeArea(
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: Color(0xffD3EAFF),
                borderRadius: BorderRadius.circular(35),
              ),
              height: 70,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ...List.generate(imagedata.length, (index) {
                      bool isSelected =
                          mypagecontroller.lastSelectedIndex == index;

                      return GestureDetector(
                        onTap: () {
                          mypagecontroller.goToMainPageByIndex(index);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // horizontal line above icon
                            Container(
                              width: 25,
                              height: 3,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primarycolor2
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            SizedBox(height: 3),
                            Image.asset(
                              imagedata[index],
                              width: 25,
                              height: 25,
                              color: isSelected
                                  ? AppColors.primarycolor2
                                  : Colors.grey,
                            ),
                            Text(
                              languagesController.tr(namesKeys[index]),
                              style: TextStyle(
                                fontSize: 12,
                                color: isSelected
                                    ? AppColors.primarycolor2
                                    : Colors.grey,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).asMap().entries.expand((entry) {
                      if (entry.key == 1) {
                        return [entry.value, SizedBox(width: 20)];
                      }
                      return [entry.value];
                    }).toList(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A page of the stack. While hidden it keeps its state but does no work: its
/// animations stop and it is not rebuilt when the keyboard opens.
class _StackedPage extends StatefulWidget {
  final bool isVisible;
  final Widget child;

  const _StackedPage({required this.isVisible, required this.child});

  @override
  State<_StackedPage> createState() => _StackedPageState();
}

class _StackedPageState extends State<_StackedPage> {
  MediaQueryData? _mediaQuery;

  @override
  Widget build(BuildContext context) {
    final current = MediaQuery.of(context);
    if (widget.isVisible || _mediaQuery == null) _mediaQuery = current;
    return MediaQuery(
      data: _mediaQuery!,
      child: TickerMode(enabled: widget.isVisible, child: widget.child),
    );
  }
}
