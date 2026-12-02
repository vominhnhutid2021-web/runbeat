import 'package:flutter/material.dart';

/// Thang màu heatmap pace: chậm (tím xanh) → xanh lá → vàng → nhanh (đỏ).
class PaceColors {
  PaceColors._();

  static const slow = Color(0xFF6366F1);
  static const _stops = [
    Color(0xFF6366F1),
    Color(0xFF16A34A),
    Color(0xFFFACC15),
    Color(0xFFEF4444),
  ];

  /// [t] = 0 (chậm nhất) .. 1 (nhanh nhất)
  static Color at(double t) {
    final v = t.clamp(0.0, 1.0).toDouble() * (_stops.length - 1);
    final i = v.floor().clamp(0, _stops.length - 2);
    return Color.lerp(_stops[i], _stops[i + 1], v - i)!;
  }

  static const gradient = LinearGradient(colors: _stops);
}
