import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

/// Đếm bước chân cả ngày, chia theo từng giờ.
///
/// Cảm biến bước của Android (step counter) đếm tổng số bước kể từ lúc bật
/// máy, kể cả khi app đang tắt. Mỗi lần nhận được số mới, ta lấy hiệu số so với
/// lần trước rồi cộng vào các giờ tương ứng. Nếu app bị tắt lâu, số bước trong
/// khoảng đó được chia đều cho các giờ đã trôi qua (gần đúng).
class StepService extends ChangeNotifier {
  StepService._();
  static final StepService instance = StepService._();

  /// "2026-12-02" → 24 số bước theo giờ.
  final Map<String, List<int>> _hourly = {};

  int? _lastRaw; // số bước cảm biến lần trước
  DateTime? _lastTime;
  StreamSubscription<StepCount>? _sub;

  /// Cảm biến hoạt động chưa (false trên máy ảo / máy không có cảm biến).
  bool sensorActive = false;
  String? sensorError;
  DateTime? lastUpdate;

  /// Số ngày dữ liệu giữ lại.
  static const _keepDays = 90;

  // ===================== Khởi động =====================

  Future<void> start() async {
    if (_sub != null) return;
    if (!await Permission.activityRecognition.isGranted) {
      sensorError = 'Chưa cấp quyền Vận động';
      notifyListeners();
      return;
    }
    sensorError = null;
    _sub = Pedometer.stepCountStream.listen(
      _onStep,
      onError: (Object e) {
        sensorActive = false;
        sensorError = 'Máy này không có cảm biến bước chân';
        _sub?.cancel();
        _sub = null;
        notifyListeners();
      },
    );
  }

  void _onStep(StepCount e) {
    sensorActive = true;
    sensorError = null;
    final now = DateTime.now();
    final raw = e.steps;

    if (_lastRaw == null || _lastTime == null) {
      // Lần đầu: chỉ lấy mốc, chưa biết số bước trước đó thuộc giờ nào.
      _lastRaw = raw;
      _lastTime = now;
      lastUpdate = now;
      notifyListeners();
      return;
    }

    var delta = raw - _lastRaw!;
    if (delta < 0) delta = raw; // máy vừa khởi động lại → bộ đếm về 0
    if (delta > 0) _distribute(delta, _lastTime!, now);

    _lastRaw = raw;
    _lastTime = now;
    lastUpdate = now;
    notifyListeners();
  }

  /// Chia [steps] bước vào các giờ từ [from] đến [to] theo số phút trong mỗi giờ.
  void _distribute(int steps, DateTime from, DateTime to) {
    final sameHour = from.year == to.year &&
        from.month == to.month &&
        from.day == to.day &&
        from.hour == to.hour;
    if (sameHour || !to.isAfter(from)) {
      _add(to, steps);
      return;
    }

    // Giới hạn tối đa 3 ngày để tránh chia quá mỏng
    final start = to.difference(from) > const Duration(days: 3)
        ? to.subtract(const Duration(days: 3))
        : from;
    final totalMinutes = to.difference(start).inMinutes.clamp(1, 1 << 30);

    var cursor = start;
    var given = 0;
    while (cursor.isBefore(to)) {
      final nextHour =
          DateTime(cursor.year, cursor.month, cursor.day, cursor.hour + 1);
      final end = nextHour.isBefore(to) ? nextHour : to;
      final minutes = end.difference(cursor).inMinutes;
      final share = (steps * minutes / totalMinutes).floor();
      if (share > 0) _add(cursor, share);
      given += share;
      cursor = end;
    }
    if (steps - given > 0) _add(to, steps - given); // phần lẻ dồn vào giờ hiện tại
  }

  void _add(DateTime t, int steps) {
    final hours = _hourly.putIfAbsent(_key(t), () => List.filled(24, 0));
    hours[t.hour] += steps;
  }

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ===================== Truy vấn =====================

  List<int> hoursOf(DateTime day) =>
      List.unmodifiable(_hourly[_key(day)] ?? List.filled(24, 0));

  int stepsOn(DateTime day) =>
      (_hourly[_key(day)] ?? const <int>[]).fold(0, (a, b) => a + b);

  int get today => stepsOn(DateTime.now());

  /// Số bước [n] ngày gần nhất, cũ nhất đứng đầu, hôm nay đứng cuối.
  List<int> lastDays(int n) {
    final now = DateTime.now();
    return List.generate(
        n, (i) => stepsOn(DateTime(now.year, now.month, now.day - (n - 1 - i))));
  }

  /// Số bước các ngày Thứ Hai → Chủ Nhật của tuần hiện tại.
  List<int> thisWeek() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    return List.generate(
        7, (i) => stepsOn(DateTime(monday.year, monday.month, monday.day + i)));
  }

  /// Tổng bước [n] tuần gần nhất (tuần tính từ Thứ Hai), tuần này đứng cuối.
  List<int> lastWeeks(int n) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    return List.generate(n, (w) {
      final start = DateTime(
          monday.year, monday.month, monday.day - 7 * (n - 1 - w));
      var sum = 0;
      for (var i = 0; i < 7; i++) {
        sum += stepsOn(DateTime(start.year, start.month, start.day + i));
      }
      return sum;
    });
  }

  /// Số bước thô từ cảm biến (để tính cadence khi chạy). null nếu chưa có.
  int? get rawSteps => sensorActive ? _lastRaw : null;

  bool get hasData => _hourly.values.any((h) => h.any((v) => v > 0));

  // ===================== Dữ liệu mẫu =====================

  /// Tạo dữ liệu mẫu 8 tuần (dùng trên máy ảo, khi thuyết trình).
  void generateSampleData() {
    final rand = math.Random(42);
    final now = DateTime.now();
    // Hình dáng một ngày điển hình: sáng đi làm, trưa, chiều tối
    const profile = [
      0, 0, 0, 0, 0, 10, 120, 600, 900, 400, 250, 300, //
      650, 450, 250, 300, 420, 500, 800, 700, 300, 150, 60, 20,
    ];
    for (var d = 55; d >= 0; d--) {
      final day = DateTime(now.year, now.month, now.day - d);
      final dayFactor = 0.6 + rand.nextDouble() * 0.8; // ngày ít, ngày nhiều
      final hours = List<int>.generate(24, (h) {
        if (d == 0 && h > now.hour) return 0; // giờ chưa tới
        final base = profile[h] * dayFactor;
        return (base * (0.7 + rand.nextDouble() * 0.6)).round();
      });
      _hourly[_key(day)] = hours;
    }
    notifyListeners();
  }

  void clearData() {
    _hourly.clear();
    notifyListeners();
  }

  // ===================== Lưu / nạp =====================

  Map<String, dynamic> toJson() {
    // bỏ dữ liệu quá cũ
    final cutoff = DateTime.now().subtract(const Duration(days: _keepDays));
    _hourly.removeWhere((k, _) {
      final d = DateTime.tryParse(k);
      return d != null && d.isBefore(cutoff);
    });
    return {
      'hourly': _hourly,
      'lastRaw': _lastRaw,
      'lastTime': _lastTime?.toIso8601String(),
    };
  }

  void loadJson(Map<String, dynamic> j) {
    _hourly.clear();
    (j['hourly'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
      _hourly[k] = (v as List).map((e) => (e as num).toInt()).toList();
    });
    _lastRaw = (j['lastRaw'] as num?)?.toInt();
    final t = j['lastTime'] as String?;
    _lastTime = t == null ? null : DateTime.tryParse(t);
    notifyListeners();
  }
}
