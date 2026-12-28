import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:teknurpay/pages/network.dart';
import 'package:teknurpay/pages/orders.dart';
import 'package:teknurpay/pages/transaction_type.dart';

import '../pages/homepages.dart';

class Mypagecontroller extends GetxController {
  // Reuse the exact same main-page Widget objects throughout navigation.
  late final List<Widget> mainPages = [
    Homepages(),
    TransactionsType(),
    Orders(),
    Network(),
  ];

  /// The main page, then the inner pages opened on top of it.
  late final RxList<Widget> pageStack = <Widget>[mainPages[0]].obs;

  /// Main pages kept alive by the BaseScreen, by index: going back to one of
  /// them shows it at once, without building and loading it again.
  final RxList<int> openTabs = <int>[0].obs;

  int lastSelectedIndex = 0;
  bool _dropTabOnLeave = false;
  Function(int)? updateIndexCallback;

  final List<(int, VoidCallback)> _tabListeners = [];

  void setUpdateIndexCallback(Function(int) callback) {
    updateIndexCallback = callback;
  }

  /// [onShownAgain] runs when the user comes back from another main page to
  /// the page at [index]; see [MainTabRefresh].
  void addTabListener(int index, VoidCallback onShownAgain) =>
      _tabListeners.add((index, onShownAgain));

  void removeTabListener(int index, VoidCallback onShownAgain) =>
      _tabListeners.remove((index, onShownAgain));

  /// Whether the main page at [index] is on the screen, with no inner page
  /// on top of it.
  bool isTabVisible(int index) =>
      lastSelectedIndex == index &&
      pageStack.length == 1 &&
      identical(pageStack.first, mainPages[index]);

  void changePage(Widget page, {bool isMainPage = true}) {
    // Double tap, or a menu entry of the page that is open already.
    if (!isMainPage && pageStack.last.runtimeType == page.runtimeType) return;

    // The page being left stays alive: its text field must not keep the
    // keyboard open.
    FocusManager.instance.primaryFocus?.unfocus();
    if (isMainPage) {
      final index = mainPages.indexWhere(
        (element) => element.runtimeType == page.runtimeType,
      );

      if (index >= 0) {
        _openTab(index);
      } else {
        pageStack.assignAll([page]);
      }
    } else {
      pageStack.add(page);
    }

    updateIndexCallback?.call(isMainPage ? lastSelectedIndex : -1);
  }

  void _openTab(int index) {
    final previous = lastSelectedIndex;
    if (index != previous && _dropTabOnLeave) {
      _dropTabOnLeave = false;
      openTabs.remove(previous);
    }

    final wasOpen = openTabs.contains(index);
    lastSelectedIndex = index;
    if (!wasOpen) openTabs.add(index);
    pageStack.assignAll([mainPages[index]]);

    // A page opened for the first time loads its data by itself.
    if (wasOpen && index != previous) {
      for (final (tab, onShownAgain) in _tabListeners.toList()) {
        if (tab == index) onShownAgain();
      }
    }
  }

  void goBack() {
    if (pageStack.length <= 1) return;

    pageStack.removeLast();
    updateIndexCallback?.call(pageStack.length == 1 ? lastSelectedIndex : -1);
  }

  void goToMainPageByIndex(int index) {
    if (index < 0 || index >= mainPages.length) return;
    changePage(mainPages[index], isMainPage: true);
  }

  /// Keeps only the current main page: the others are built anew the next time
  /// they are opened. With [currentToo] the current one as well, once left.
  void closeHiddenTabs({bool currentToo = false}) {
    openTabs.assignAll([lastSelectedIndex]);
    _dropTabOnLeave = currentToo;
  }

  /// For the next user, at logout: nothing is loaded here.
  void reset() {
    lastSelectedIndex = 0;
    _dropTabOnLeave = false;
    openTabs.assignAll([0]);
    pageStack.assignAll([mainPages[0]]);
    updateIndexCallback?.call(0);
  }
}

/// For the State of a main page. The page stays alive while the user is on
/// another one, so it refreshes its data in [onTabShownAgain].
mixin MainTabRefresh<T extends StatefulWidget> on State<T> {
  /// Index of the page in [Mypagecontroller.mainPages].
  int get tabIndex;

  void onTabShownAgain();

  final Mypagecontroller _pages = Get.find<Mypagecontroller>();

  @override
  void initState() {
    super.initState();
    _pages.addTabListener(tabIndex, onTabShownAgain);
  }

  @override
  void dispose() {
    _pages.removeTabListener(tabIndex, onTabShownAgain);
    super.dispose();
  }
}
