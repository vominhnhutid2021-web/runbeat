import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// Đếm bước chân trực tiếp bằng cảm biến gia tốc trong lúc chạy.
///
/// Bộ đếm bước có sẵn của nhiều máy (nhất là Xiaomi) gom bước rồi báo trễ,
/// hoặc đếm thiếu khi cầm máy trên tay → cadence sai. Ở đây app tự phát hiện
/// "cú nhún" mỗi lần bàn chân chạm đất:
///   1. độ lớn gia tốc |a| = √(x² + y² + z²)
///   2. lọc thông thấp (bỏ rung nhỏ) và trừ nền chậm (bỏ trọng lực)
///   3. mỗi lần tín hiệu vượt ngưỡng thích nghi → 1 bước
///      (cách bước trước ≥ 250 ms, tức tối đa 240 bước/phút)
class CadenceDetector {
  StreamSubscription<AccelerometerEvent>? _sub;

  double _lp = 9.8; // gia tốc đã lọc thông thấp
  double _base = 9.8; // nền chậm (≈ trọng lực)
  double _amp = 0.8; // biên độ trung bình của tín hiệu
  bool _armed = true; // phải xuống dưới 0 rồi mới tính bước tiếp theo
  DateTime? _lastStep;

  final List<DateTime> _steps = [];

  /// Tổng số bước đã đếm.
  int totalSteps = 0;

  bool get running => _sub != null;

  void start() {
    if (_sub != null) return;
    try {
      _sub = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval, // ~50 mẫu/giây
      ).listen(_onEvent, onError: (_) => stop(), cancelOnError: true);
    } catch (_) {
      _sub = null; // máy không có cảm biến gia tốc
    }
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  /// Tạm dừng buổi chạy: bỏ các bước cũ để cadence không bị kéo xuống.
  void clearWindow() => _steps.clear();

  void _onEvent(AccelerometerEvent e) {
    final mag = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    _lp += 0.3 * (mag - _lp);
    _base += 0.02 * (mag - _base);
    final s = _lp - _base;

    _amp += 0.02 * (s.abs() - _amp);
    final threshold = math.max(0.4, _amp * 1.1);

    final now = DateTime.now();
    if (_armed && s > threshold) {
      final last = _lastStep;
      if (last == null || now.difference(last).inMilliseconds >= 250) {
        _lastStep = now;
        _steps.add(now);
        totalSteps++;
      }
      _armed = false;
    } else if (s < 0) {
      _armed = true;
    }

    // chỉ giữ 30 giây gần nhất
    final cutoff = now.subtract(const Duration(seconds: 30));
    while (_steps.isNotEmpty && _steps.first.isBefore(cutoff)) {
      _steps.removeAt(0);
    }
  }

  /// Cadence (bước/phút) trong khoảng 20 giây gần nhất.
  /// null nếu chưa đủ dữ liệu hoặc đang đứng yên.
  int? get cadence {
    if (_steps.length < 8) return null;
    final now = DateTime.now();
    final from = now.subtract(const Duration(seconds: 20));
    final recent = _steps.where((t) => t.isAfter(from)).toList();
    if (recent.length < 8) return null;
    final span = now.difference(recent.first).inMilliseconds / 1000;
    if (span < 5) return null;
    return (recent.length / span * 60).round();
  }
}
