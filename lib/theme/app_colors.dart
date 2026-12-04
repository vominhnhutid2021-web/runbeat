import 'package:flutter/material.dart';

/// Một bộ màu đầy đủ của app (tối hoặc sáng).
class AppPalette {
  const AppPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceLight,
    required this.border,
    required this.lime,
    required this.limeDark,
    required this.coral,
    required this.textPrimary,
    required this.textSecondary,
    required this.textOnLime,
    required this.zone1,
    required this.zone2,
    required this.zone4,
  });

  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceLight;
  final Color border;
  final Color lime;
  final Color limeDark;
  final Color coral;
  final Color textPrimary;
  final Color textSecondary;
  final Color textOnLime;
  final Color zone1;
  final Color zone2;
  final Color zone4;

  /// Tông tối (mặc định) — điểm nhấn xanh chanh.
  static const dark = AppPalette(
    isDark: true,
    background: Color(0xFF0E1116),
    surface: Color(0xFF1B1F27),
    surfaceLight: Color(0xFF262B35),
    border: Color(0xFF2E3440),
    lime: Color(0xFFC1F23A),
    limeDark: Color(0xFF3D4A1A),
    coral: Color(0xFFFF6B5E),
    textPrimary: Color(0xFFF5F7FA),
    textSecondary: Color(0xFF9AA3B2),
    textOnLime: Color(0xFF0E1116),
    zone1: Color(0xFF9AA3B2),
    zone2: Color(0xFF5B9DFF),
    zone4: Color(0xFFFFB547),
  );

  /// Tông sáng — nền xám rất nhạt, thẻ trắng. Xanh chanh được làm đậm hơn
  /// để chữ/icon màu nhấn vẫn đọc rõ trên nền trắng.
  static const light = AppPalette(
    isDark: false,
    background: Color(0xFFF3F5F8),
    surface: Color(0xFFFFFFFF),
    surfaceLight: Color(0xFFE5E9EF),
    border: Color(0xFFD7DCE4),
    lime: Color(0xFF5E9600),
    limeDark: Color(0xFFDCEBB8),
    coral: Color(0xFFE5483B),
    textPrimary: Color(0xFF141820),
    textSecondary: Color(0xFF5E6878),
    textOnLime: Color(0xFFFFFFFF),
    zone1: Color(0xFF8A94A6),
    zone2: Color(0xFF2F7BF0),
    zone4: Color(0xFFEA8C00),
  );
}

/// Bảng màu RunBeat. Các màu là getter đọc từ bảng màu đang dùng
/// ([current]) nên đổi theme sáng/tối chỉ cần đổi [current] rồi vẽ lại app.
class AppColors {
  AppColors._();

  static AppPalette current = AppPalette.dark;

  static bool get isDark => current.isDark;

  static Color get background => current.background; // nền chính
  static Color get surface => current.surface; // thẻ, ô nhập
  static Color get surfaceLight => current.surfaceLight; // track tiến độ
  static Color get border => current.border;

  static Color get lime => current.lime; // màu nhấn chính
  static Color get limeDark => current.limeDark; // cột biểu đồ tương lai
  static Color get coral => current.coral; // nút Tạm dừng / dừng

  static Color get textPrimary => current.textPrimary;
  static Color get textSecondary => current.textSecondary;
  static Color get textOnLime => current.textOnLime;

  // Màu vùng nhịp tim Zone 1 → 5
  static Color get zone1 => current.zone1;
  static Color get zone2 => current.zone2;
  static Color get zone3 => lime;
  static Color get zone4 => current.zone4;
  static Color get zone5 => coral;

  /// Màu thương hiệu cố định (logo, ảnh chia sẻ) — không đổi theo theme.
  static const brandLime = Color(0xFFC1F23A);
  static const brandDark = Color(0xFF0E1116);
}
