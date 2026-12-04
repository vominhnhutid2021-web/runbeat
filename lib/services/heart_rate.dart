import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme/app_colors.dart';

/// Vùng nhịp tim Zone 1 → 5 (theo % nhịp tim tối đa).
class HeartZones {
  HeartZones._();

  static const names = ['Hồi phục', 'Sức bền', 'Aerobic', 'Ngưỡng', 'Tối đa'];
  /// Getter để đổi theo theme sáng/tối.
  static List<Color> get colors => [
    AppColors.zone1,
    AppColors.zone2,
    AppColors.zone3,
    AppColors.zone4,
    AppColors.zone5,
  ];

  /// Ngưỡng dưới của Zone 2..5 (tỉ lệ so với nhịp tối đa).
  static const _bounds = [0.6, 0.7, 0.8, 0.9];

  /// Nhịp tim tối đa: 220 − tuổi (chưa nhập tuổi thì lấy 190).
  static int get maxHr => AppState.instance.maxHeartRate ?? 190;

  /// Zone (1..5) của một nhịp tim.
  static int zoneOf(int bpm, [int? max]) {
    final f = bpm / (max ?? maxHr);
    var z = 1;
    for (final b in _bounds) {
      if (f >= b) z++;
    }
    return z;
  }

  /// Khoảng nhịp tim của mỗi zone, ví dụ "120–139".
  static String rangeText(int zone, [int? max]) {
    final m = max ?? maxHr;
    final lo = zone == 1 ? (m * 0.5).round() : (m * _bounds[zone - 2]).round();
    final hi = zone == 5 ? m : (m * _bounds[zone - 1]).round() - 1;
    return '$lo–$hi';
  }

  static Color colorOf(int zone) => colors[(zone - 1).clamp(0, 4)];
}

/// Mô phỏng nhịp tim khi chưa có dây đeo ngực: tăng theo tốc độ chạy,
/// tăng dần theo thời gian (cardiac drift), giảm từ từ khi tạm dừng.
class HeartRateSimulator {
  HeartRateSimulator({int? restHr, int? maxHr})
      : rest = restHr ?? 65,
        max = maxHr ?? HeartZones.maxHr {
    _bpm = rest + 10.0;
  }

  final int rest;
  final int max;
  late double _bpm;
  double _elapsedMin = 0;
  final _rand = math.Random();

  int get bpm => _bpm.round();

  /// Tiến thêm [seconds] giây với tốc độ [speed] m/s.
  int step({required double seconds, required double speed, bool paused = false}) {
    _elapsedMin += seconds / 60;
    double target;
    if (paused || speed < 0.5) {
      target = rest * 1.25; // đứng nghỉ
    } else {
      // đi bộ 1,4 m/s ≈ 62% · chạy 3 m/s ≈ 81% · 3,6 m/s ≈ 88% nhịp tối đa
      final frac = (0.45 + 0.12 * speed).clamp(0.5, 0.95).toDouble();
      // cardiac drift: +0,3% mỗi phút, tối đa +6%
      final drift = math.min(0.06, 0.003 * _elapsedMin);
      target = max * (frac + drift);
    }
    // tiến dần về mục tiêu (hằng số thời gian ~20 giây) + nhiễu nhỏ
    final k = 1 - math.exp(-seconds / 20);
    _bpm += (target - _bpm) * k + (_rand.nextDouble() - 0.5) * 1.5;
    _bpm = _bpm.clamp(rest.toDouble(), max.toDouble()).toDouble();
    return bpm;
  }
}
