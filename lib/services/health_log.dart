import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../app_state.dart';
import 'run_history.dart';

/// Ghi chép sức khỏe của một ngày.
class HealthEntry {
  HealthEntry({
    this.weightKg,
    this.sleepHours,
    this.waterMl = 0,
    this.restingHr,
  });

  double? weightKg;

  /// Giấc ngủ đêm trước (giờ).
  double? sleepHours;
  int waterMl;

  /// Nhịp tim lúc nghỉ, đo buổi sáng (bpm).
  int? restingHr;

  bool get isEmpty =>
      weightKg == null && sleepHours == null && waterMl == 0 && restingHr == null;

  Map<String, dynamic> toJson() => {
        if (weightKg != null) 'w': weightKg,
        if (sleepHours != null) 's': sleepHours,
        if (waterMl > 0) 'water': waterMl,
        if (restingHr != null) 'rhr': restingHr,
      };

  factory HealthEntry.fromJson(Map<String, dynamic> j) => HealthEntry(
        weightKg: (j['w'] as num?)?.toDouble(),
        sleepHours: (j['s'] as num?)?.toDouble(),
        waterMl: (j['water'] as num?)?.toInt() ?? 0,
        restingHr: (j['rhr'] as num?)?.toInt(),
      );
}

/// Điểm "Sẵn sàng" của một ngày.
class Readiness {
  const Readiness({
    required this.score,
    required this.hasData,
    this.sleepScore,
    this.hrScore,
    required this.loadScore,
    this.restingHr,
    this.baselineHr,
    this.sleepHours,
    required this.recentKm,
  });

  final int score;

  /// false nếu chưa nhập giấc ngủ lẫn nhịp tim nghỉ hôm nay.
  final bool hasData;
  final int? sleepScore;
  final int? hrScore;
  final int loadScore;
  final int? restingHr;
  final int? baselineHr;
  final double? sleepHours;
  final double recentKm;

  String get label {
    if (score >= 80) return 'Rất tốt';
    if (score >= 65) return 'Khá tốt';
    if (score >= 50) return 'Trung bình';
    return 'Cần nghỉ ngơi';
  }

  String get advice {
    if (score >= 80) {
      return 'Cơ thể hồi phục tốt. Có thể chạy nhanh: tempo hoặc interval ở Zone 4.';
    }
    if (score >= 65) return 'Nên chạy nhẹ đến vừa ở Zone 2–3.';
    if (score >= 50) return 'Chạy chậm ở Zone 2 và rút ngắn quãng đường.';
    return 'Nên nghỉ hoặc chỉ đi bộ nhẹ ở Zone 1 hôm nay.';
  }
}

/// Nhật ký sức khỏe: cân nặng, giấc ngủ, nước uống, nhịp tim nghỉ theo ngày.
/// Chỉ để tham khảo, không phải chẩn đoán y tế.
class HealthLog extends ChangeNotifier {
  HealthLog._();
  static final HealthLog instance = HealthLog._();

  final Map<String, HealthEntry> _days = {};

  static String key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  HealthEntry entryFor(DateTime d) => _days[key(d)] ?? HealthEntry();
  HealthEntry get today => entryFor(DateTime.now());

  HealthEntry _edit(DateTime d) => _days.putIfAbsent(key(d), HealthEntry.new);

  /// [n] ngày gần nhất, cũ nhất đứng đầu.
  List<(DateTime, HealthEntry)> lastDays(int n) {
    final now = _day(DateTime.now());
    return List.generate(n, (i) {
      final d = DateTime(now.year, now.month, now.day - (n - 1 - i));
      return (d, entryFor(d));
    });
  }

  // ===================== Ghi =====================

  void setWeight(double kg) {
    _edit(DateTime.now()).weightKg = kg;
    AppState.instance.setWeight(kg); // để BMI, calo dùng cân nặng mới
    notifyListeners();
  }

  void setSleep(double hours) {
    _edit(DateTime.now()).sleepHours = hours;
    notifyListeners();
  }

  void addWater(int ml) {
    final e = _edit(DateTime.now());
    e.waterMl = math.max(0, e.waterMl + ml);
    notifyListeners();
  }

  void setRestingHr(int bpm) {
    _edit(DateTime.now()).restingHr = bpm;
    notifyListeners();
  }

  // ===================== Tính toán =====================

  /// Lượng nước nên uống mỗi ngày ≈ 35 ml × cân nặng.
  int get waterGoalMl {
    final w = latestWeight ?? AppState.instance.weightKg;
    return w == null ? 2000 : (w * 35 / 50).round() * 50;
  }

  double? get latestWeight {
    for (final (_, e) in lastDays(60).reversed) {
      if (e.weightKg != null) return e.weightKg;
    }
    return null;
  }

  /// Nhịp tim nghỉ gần nhất trong 7 ngày.
  int? get latestRestingHr {
    for (final (_, e) in lastDays(7).reversed) {
      if (e.restingHr != null) return e.restingHr;
    }
    return null;
  }

  Readiness readiness() {
    final todayEntry = today;

    // 1) Giấc ngủ: 7,5–9 giờ là tốt nhất
    int? sleepScore;
    final h = todayEntry.sleepHours;
    if (h != null) {
      var s = (h - 4) / 3.5 * 80 + 20;
      if (h > 9.5) s = 90;
      sleepScore = s.clamp(0, 100).round();
    }

    // 2) Nhịp tim nghỉ so với trung bình 7 ngày trước
    int? hrScore;
    int? baseline;
    final rhr = todayEntry.restingHr;
    final previous = [
      for (final (d, e) in lastDays(8))
        if (key(d) != key(DateTime.now()) && e.restingHr != null) e.restingHr!,
    ];
    if (previous.isNotEmpty) {
      baseline = (previous.reduce((a, b) => a + b) / previous.length).round();
    }
    if (rhr != null) {
      final diff = rhr - (baseline ?? 60);
      // cao hơn bình thường mỗi 1 bpm → trừ 8 điểm
      hrScore = (100 - math.max(0, diff) * 8).clamp(0, 100).round();
    }

    // 3) Tải tập luyện: quãng đường chạy trong 48 giờ qua
    final since = DateTime.now().subtract(const Duration(hours: 48));
    final recentKm = RunHistory.instance.allOldestFirst
            .where((r) => r.startTime.isAfter(since))
            .fold<double>(0, (s, r) => s + r.distance) /
        1000;
    final loadScore = (100 - recentKm * 6).clamp(40, 100).round();

    // Gộp theo trọng số những phần đang có
    var sum = loadScore * 0.15;
    var weight = 0.15;
    if (sleepScore != null) {
      sum += sleepScore * 0.5;
      weight += 0.5;
    }
    if (hrScore != null) {
      sum += hrScore * 0.35;
      weight += 0.35;
    }

    return Readiness(
      score: (sum / weight).round(),
      hasData: sleepScore != null || hrScore != null,
      sleepScore: sleepScore,
      hrScore: hrScore,
      loadScore: loadScore,
      restingHr: rhr,
      baselineHr: baseline,
      sleepHours: h,
      recentKm: recentKm,
    );
  }

  /// Chỉ số BMI và phân loại theo chuẩn châu Á – Thái Bình Dương.
  static (double, String)? bmiOf(double? weightKg, double? heightCm) {
    if (weightKg == null || heightCm == null || heightCm == 0) return null;
    final m = heightCm / 100;
    final bmi = weightKg / (m * m);
    final String label;
    if (bmi < 18.5) {
      label = 'Thiếu cân';
    } else if (bmi < 23) {
      label = 'Bình thường';
    } else if (bmi < 25) {
      label = 'Thừa cân';
    } else {
      label = 'Béo phì';
    }
    return (bmi, label);
  }

  // ===================== Dữ liệu mẫu =====================

  /// Tạo 21 ngày dữ liệu mẫu để thử biểu đồ và điểm Sẵn sàng.
  void generateSampleData() {
    final rand = math.Random(7);
    final now = _day(DateTime.now());
    final baseW = AppState.instance.weightKg ?? 62;
    for (var i = 20; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      _days[key(d)] = HealthEntry(
        weightKg: double.parse(
            (baseW + 0.8 - i * 0.04 + (rand.nextDouble() - 0.5) * 0.4)
                .toStringAsFixed(1)),
        sleepHours: double.parse(
            (6 + rand.nextDouble() * 2.5).toStringAsFixed(1)),
        waterMl: i == 0 ? 750 : 1500 + rand.nextInt(8) * 125,
        restingHr: 56 + rand.nextInt(7),
      );
    }
    AppState.instance.setWeight(_days[key(now)]!.weightKg!);
    notifyListeners();
  }

  void clear() {
    _days.clear();
    notifyListeners();
  }

  // ===================== Lưu / nạp =====================

  Map<String, dynamic> toJson() => {
        for (final e in _days.entries)
          if (!e.value.isEmpty) e.key: e.value.toJson(),
      };

  void loadJson(Map<String, dynamic> j) {
    _days.clear();
    j.forEach((k, v) => _days[k] = HealthEntry.fromJson(v as Map<String, dynamic>));
    notifyListeners();
  }

  /// Gộp dữ liệu từ mây: ngày nào máy chưa có thì lấy từ mây.
  void mergeJson(Map<String, dynamic> j) {
    j.forEach((k, v) {
      _days.putIfAbsent(k, () => HealthEntry.fromJson(v as Map<String, dynamic>));
    });
    notifyListeners();
  }
}
