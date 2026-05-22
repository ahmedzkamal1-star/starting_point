import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:one_pixel/core/services/cache_service.dart';

/// مزود الحالة للتحكم في ثيم التطبيق
final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) {
  return ThemeNotifier();
});

class ThemeNotifier extends StateNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.light) {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final saved = AppCacheService.getData('app_theme');
    if (saved == 'dark') state = ThemeMode.dark;
    if (saved == 'light') state = ThemeMode.light;
  }

  void toggleTheme() {
    if (state == ThemeMode.light) {
      state = ThemeMode.dark;
      AppCacheService.saveData('app_theme', 'dark');
    } else {
      state = ThemeMode.light;
      AppCacheService.saveData('app_theme', 'light');
    }
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
    AppCacheService.saveData('app_theme', mode == ThemeMode.dark ? 'dark' : 'light');
  }
}
