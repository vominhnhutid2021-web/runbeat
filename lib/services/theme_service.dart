import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import 'run_tracker.dart';

/// Lựa chọn giao diện của người dùng.
enum AppThemeMode {
  dark('Tối', Icons.dark_mode_rounded),
  light('Sáng', Icons.light_mode_rounded),
  system('Theo máy', Icons.brightness_auto_rounded);

  const AppThemeMode(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Quản lý theme sáng/tối.
///
/// Lựa chọn được lưu riêng trên máy (không theo tài khoản), vì mỗi điện thoại
/// có thể muốn một kiểu khác nhau.
class ThemeService extends ChangeNotifier with WidgetsBindingObserver {
  ThemeService._();
  static final ThemeService instance = ThemeService._();

  static const _kTheme = 'theme_v1';
  SharedPreferences? _prefs;

  AppThemeMode mode = AppThemeMode.dark;

  /// Tăng mỗi lần bảng màu thực sự đổi — dùng làm key để vẽ lại toàn bộ app.
  int generation = 0;

  /// Đổi theme trong lúc đang chạy sẽ dựng lại màn hình chạy,
  /// nên hoãn tới khi kết thúc buổi chạy.
  bool _pending = false;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs!.getString(_kTheme);
    mode = AppThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => AppThemeMode.dark,
    );
    AppColors.current = _resolve();
    _applySystemBars();
    WidgetsBinding.instance.addObserver(this);
    RunTracker.instance.addListener(_onTracker);
  }

  AppPalette _resolve() {
    final dark = switch (mode) {
      AppThemeMode.dark => true,
      AppThemeMode.light => false,
      AppThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    return dark ? AppPalette.dark : AppPalette.light;
  }

  /// Đang chạy thì không cho đổi (trả về false).
  bool setMode(AppThemeMode m) {
    if (RunTracker.instance.isActive) return false;
    mode = m;
    _prefs?.setString(_kTheme, m.name);
    _apply();
    return true;
  }

  void _apply() {
    final next = _resolve();
    if (identical(next, AppColors.current)) {
      notifyListeners();
      return;
    }
    if (RunTracker.instance.isActive) {
      _pending = true;
      return;
    }
    _pending = false;
    AppColors.current = next;
    generation++;
    _applySystemBars();
    notifyListeners();
  }

  void _onTracker() {
    if (_pending && !RunTracker.instance.isActive) _apply();
  }

  /// Điện thoại tự đổi sáng/tối (chế độ "Theo máy").
  @override
  void didChangePlatformBrightness() {
    if (mode == AppThemeMode.system) _apply();
  }

  void _applySystemBars() {
    final dark = AppColors.isDark;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
    ));
  }
}
