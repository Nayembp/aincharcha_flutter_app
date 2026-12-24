import 'package:flutter/material.dart';

class SubPageEntry {
  final Widget page;
  final String? title;
  const SubPageEntry({required this.page, this.title});
}

class ShellNavigationProvider extends ChangeNotifier {
  int _currentTabIndex = 0;
  final List<SubPageEntry> _subPageStack = [];
  bool _localSubPageActive = false; // Add flag for local screen state back button

  int get currentTabIndex => _currentTabIndex;
  Widget? get subPage => _subPageStack.isNotEmpty ? _subPageStack.last.page : null;
  String? get subPageTitle => _subPageStack.isNotEmpty ? _subPageStack.last.title : null;
  bool get hasSubPage => _subPageStack.isNotEmpty;
  int get subPageCount => _subPageStack.length;

  bool get localSubPageActive => _localSubPageActive;

  void setLocalSubPageActive(bool value) {
    if (_localSubPageActive != value) {
      _localSubPageActive = value;
      // Do not notifyListeners() here to avoid unnecessary rebuilds, it's just a state flag for back button
    }
  }

  void switchTab(int index) {
    if (_currentTabIndex == index && _subPageStack.isEmpty) return;
    _currentTabIndex = index;
    _subPageStack.clear();
    notifyListeners();
  }

  void pushSubPage(Widget page, {String? title}) {
    _subPageStack.add(SubPageEntry(page: page, title: title));
    notifyListeners();
  }

  bool popSubPage() {
    if (_subPageStack.isNotEmpty) {
      _subPageStack.removeLast();
      notifyListeners();
      return true;
    }
    return false;
  }

  void clearSubPages() {
    if (_subPageStack.isNotEmpty) {
      _subPageStack.clear();
      notifyListeners();
    }
  }
}
