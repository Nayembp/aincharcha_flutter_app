import 'package:flutter/material.dart';
import '../core/services/storage_service.dart';
import '../core/theme/app_colors.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode = false;
  String _currentPaletteKey = 'aincharcha_brand';
  bool _isGlassmorphic = true;

  bool get isDarkMode => _isDarkMode;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;
  String get paletteKey => _currentPaletteKey;
  ThemePalette get currentPalette => AppColors.currentPalette;
  bool get isGlassmorphic => _isGlassmorphic;

  ThemeProvider() {
    _isDarkMode = StorageService.isDarkMode();
    _currentPaletteKey = StorageService.getThemePalette();
    _isGlassmorphic = StorageService.isGlassmorphic();
    AppColors.setPalette(_currentPaletteKey);
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    StorageService.setDarkMode(_isDarkMode);
    notifyListeners();
  }

  void setDarkMode(bool isDark) {
    _isDarkMode = isDark;
    StorageService.setDarkMode(_isDarkMode);
    notifyListeners();
  }

  void toggleGlassmorphic() {
    _isGlassmorphic = !_isGlassmorphic;
    StorageService.setGlassmorphic(_isGlassmorphic);
    notifyListeners();
  }

  void setGlassmorphic(bool isGlass) {
    _isGlassmorphic = isGlass;
    StorageService.setGlassmorphic(_isGlassmorphic);
    notifyListeners();
  }

  void setPalette(String key) {
    if (AppColors.palettes.containsKey(key)) {
      _currentPaletteKey = key;
      AppColors.setPalette(key);
      StorageService.setThemePalette(key);
      notifyListeners();
    }
  }
}