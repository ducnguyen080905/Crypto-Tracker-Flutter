import 'package:crytoapp/models/LocalStorage.dart';
import 'package:flutter/material.dart';

class ThemeProvider with ChangeNotifier {
  late ThemeMode themeMode;

  ThemeProvider(String theme) {
    themeMode = theme == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  bool get isDark => themeMode == ThemeMode.dark;

  Future<void> toggleTheme() async {
    themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    await LocalStorage.saveTheme(isDark ? 'dark' : 'light');
  }
}
