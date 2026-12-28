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
  VoidCallback? _localBackHandler;

  int get currentTabIndex => _currentTabIndex;
  Widget? get subPage => _subPageStack.isNotEmpty ? _subPageStack.last.page : null;
  String? get subPageTitle => _subPageStack.isNotEmpty ? _subPageStack.last.title : null;
  bool get hasSubPage => _subPageStack.isNotEmpty;
  int get subPageCount => _subPageStack.length;

  bool get localSubPageActive => _localSubPageActive;

  void setLocalSubPageActive(bool value) {
    if (_localSubPageActive != value) {
      _localSubPageActive = value;
    }
  }

  void setLocalBackHandler(VoidCallback? handler) {
    _localBackHandler = handler;
    _localSubPageActive = handler != null;
  }

  bool handleBack() {
    if (_localBackHandler != null) {
      final handler = _localBackHandler!;
      _localBackHandler = null;
      _localSubPageActive = false;
      handler();
      return true;
    }
    return popSubPage();
  }

  void switchTab(int index) {
    if (_currentTabIndex == index && _subPageStack.isEmpty) return;
    _currentTabIndex = index;
    _subPageStack.clear();
    _localBackHandler = null;
    _localSubPageActive = false;
    notifyListeners();
  }

  void pushSubPage(Widget page, {String? title}) {
    _localBackHandler = null;
    _localSubPageActive = false;
    _subPageStack.add(SubPageEntry(page: page, title: title));
    notifyListeners();
  }

  bool popSubPage() {
    if (_subPageStack.isNotEmpty) {
      _localBackHandler = null;
      _localSubPageActive = false;
      _subPageStack.removeLast();
      notifyListeners();
      return true;
    }
    return false;
  }

  void clearSubPages() {
    if (_subPageStack.isNotEmpty) {
      _localBackHandler = null;
      _localSubPageActive = false;
      _subPageStack.clear();
      notifyListeners();
    }
  }
}
