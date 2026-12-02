import 'package:flutter/material.dart';

/// Bảng màu RunBeat — tông tối, điểm nhấn xanh chanh.
class AppColors {
  AppColors._();

  static const background = Color(0xFF0E1116); // nền chính
  static const surface = Color(0xFF1B1F27); // thẻ, ô nhập
  static const surfaceLight = Color(0xFF262B35); // viền, track tiến độ
  static const border = Color(0xFF2E3440);

  static const lime = Color(0xFFC1F23A); // màu nhấn chính
  static const limeDark = Color(0xFF3D4A1A); // lime mờ (cột biểu đồ tương lai)
  static const coral = Color(0xFFFF6B5E); // nút Tạm dừng / dừng

  static const textPrimary = Color(0xFFF5F7FA);
  static const textSecondary = Color(0xFF9AA3B2);
  static const textOnLime = Color(0xFF0E1116);

  // Màu vùng nhịp tim Zone 1 → 5
  static const zone1 = Color(0xFF9AA3B2);
  static const zone2 = Color(0xFF5B9DFF);
  static const zone3 = lime;
  static const zone4 = Color(0xFFFFB547);
  static const zone5 = coral;
}
