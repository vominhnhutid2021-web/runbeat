import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/run_models.dart';
import '../theme/app_colors.dart';
import 'run_tracker.dart';
import 'voice_service.dart';

// =====================================================================
// Mô tả bài tập
// =====================================================================

enum IntervalKind {
  warmup('KHỞI ĐỘNG', 'Khởi động'),
  work('CHẠY NHANH', 'Chạy nhanh'),
  rest('HỒI SỨC', 'Hồi sức'),
  cooldown('THẢ LỎNG', 'Thả lỏng');

  const IntervalKind(this.banner, this.label);
  final String banner;
  final String label;

  Color get color => switch (this) {
        IntervalKind.work => AppColors.coral,
        IntervalKind.rest => AppColors.zone2,
        _ => AppColors.lime,
      };
}

/// Một đoạn trong bài: theo thời gian (giây) hoặc theo quãng đường (mét).
class IntervalStep {
  const IntervalStep(this.kind, {this.seconds, this.meters, this.rep = 0});
  final IntervalKind kind;
  final int? seconds;
  final double? meters;

  /// Lần lặp thứ mấy (1-based) cho đoạn nhanh/hồi sức; 0 với khởi động/thả lỏng.
  final int rep;

  bool get byDistance => meters != null;

  String get targetText => byDistance
      ? '${meters!.round()} m'
      : _clock(seconds!);
}

String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Câu nói thời lượng: 90 → "1 phút 30 giây"
String _spoken(int s) {
  final m = s ~/ 60;
  final r = s % 60;
  if (m == 0) return '$r giây';
  if (r == 0) return '$m phút';
  return '$m phút $r giây';
}

/// Bài chạy biến tốc: khởi động → [reps] × (nhanh + hồi sức) → thả lỏng.
class IntervalWorkout {
  const IntervalWorkout({
    required this.name,
    required this.reps,
    this.workSec,
    this.workMeters,
    this.restSec = 60,
    this.warmupSec = 600,
    this.cooldownSec = 300,
    this.targetPace,
    this.level = '',
  });

  final String name;
  final int reps;

  /// Đoạn nhanh theo thời gian hoặc theo mét (một trong hai).
  final int? workSec;
  final double? workMeters;
  final int restSec;
  final int warmupSec;
  final int cooldownSec;

  /// Pace mục tiêu cho đoạn nhanh (giây/km), null = không nhắc.
  final int? targetPace;

  /// "Người mới" / "Trung bình" / "Nâng cao"
  final String level;

  IntervalWorkout copyWith({
    String? name,
    int? reps,
    int? workSec,
    double? workMeters,
    bool clearWork = false,
    int? restSec,
    int? warmupSec,
    int? cooldownSec,
    int? targetPace,
    bool clearPace = false,
  }) =>
      IntervalWorkout(
        name: name ?? this.name,
        reps: reps ?? this.reps,
        workSec: clearWork ? workSec : (workSec ?? this.workSec),
        workMeters: clearWork ? workMeters : (workMeters ?? this.workMeters),
        restSec: restSec ?? this.restSec,
        warmupSec: warmupSec ?? this.warmupSec,
        cooldownSec: cooldownSec ?? this.cooldownSec,
        targetPace: clearPace ? targetPace : (targetPace ?? this.targetPace),
        level: level,
      );

  String get workText => workMeters != null
      ? '${workMeters!.round()} m'
      : _spokenShort(workSec!);

  static String _spokenShort(int s) =>
      s % 60 == 0 ? '${s ~/ 60} phút' : (s < 60 ? '$s giây' : _clock(s));

  /// "6 × 400 m · nghỉ 1:30"
  String get summary =>
      '$reps × $workText · hồi sức ${_spokenShort(restSec)}';

  List<IntervalStep> get steps => [
        if (warmupSec > 0)
          IntervalStep(IntervalKind.warmup, seconds: warmupSec),
        for (var i = 1; i <= reps; i++) ...[
          IntervalStep(IntervalKind.work,
              seconds: workSec, meters: workMeters, rep: i),
          if (i < reps) IntervalStep(IntervalKind.rest, seconds: restSec, rep: i),
        ],
        if (cooldownSec > 0)
          IntervalStep(IntervalKind.cooldown, seconds: cooldownSec),
      ];

  /// Tổng thời gian ước tính (phút) — đoạn theo mét ước theo pace 5:30.
  int get estMinutes {
    final work = workSec ?? ((workMeters ?? 0) / 1000 * (targetPace ?? 330)).round();
    return ((warmupSec + cooldownSec + reps * work + (reps - 1) * restSec) / 60)
        .round();
  }

  static const presets = [
    IntervalWorkout(
      name: 'Làm quen chạy – đi bộ',
      level: 'Người mới',
      reps: 8,
      workSec: 60,
      restSec: 120,
      warmupSec: 300,
      cooldownSec: 300,
    ),
    IntervalWorkout(
      name: 'Phút nhanh – phút chậm',
      level: 'Người mới',
      reps: 10,
      workSec: 60,
      restSec: 60,
    ),
    IntervalWorkout(
      name: '6 × 400 m',
      level: 'Trung bình',
      reps: 6,
      workMeters: 400,
      restSec: 90,
    ),
    IntervalWorkout(
      name: '5 × 800 m',
      level: 'Trung bình',
      reps: 5,
      workMeters: 800,
      restSec: 120,
    ),
    IntervalWorkout(
      name: '4 × 1 km',
      level: 'Nâng cao',
      reps: 4,
      workMeters: 1000,
      restSec: 120,
    ),
    IntervalWorkout(
      name: 'Tabata chạy 30/30',
      level: 'Nâng cao',
      reps: 12,
      workSec: 30,
      restSec: 30,
    ),
  ];

  /// Đoán bài biến tốc từ mô tả trong giáo án,
  /// ví dụ "6 × 400 m nhanh, nghỉ 90 giây" hay "8 × (1 phút nhanh – 2 phút chậm)".
  static IntervalWorkout fromDescription(String desc, {String? name}) {
    final d = desc.replaceAll('x', '×');
    int? restSec;
    final rest = RegExp(r'nghỉ[^\d]*(\d+)\s*(giây|phút)').firstMatch(d);
    if (rest != null) {
      final v = int.parse(rest.group(1)!);
      restSec = rest.group(2) == 'phút' ? v * 60 : v;
    }
    final byM = RegExp(r'(\d+)\s*×\s*(\d+)\s*m\b').firstMatch(d);
    if (byM != null) {
      return IntervalWorkout(
        name: name ?? '${byM.group(1)} × ${byM.group(2)} m',
        reps: int.parse(byM.group(1)!),
        workMeters: double.parse(byM.group(2)!),
        restSec: restSec ?? 90,
      );
    }
    final byKm = RegExp(r'(\d+)\s*×\s*(\d+)\s*km').firstMatch(d);
    if (byKm != null) {
      return IntervalWorkout(
        name: name ?? '${byKm.group(1)} × ${byKm.group(2)} km',
        reps: int.parse(byKm.group(1)!),
        workMeters: double.parse(byKm.group(2)!) * 1000,
        restSec: restSec ?? 120,
      );
    }
    final byMin = RegExp(
            r'(\d+)\s*×\s*\(?\s*(\d+)\s*phút\s*(?:nhanh)?\s*[–-]\s*(\d+)\s*phút')
        .firstMatch(d);
    if (byMin != null) {
      return IntervalWorkout(
        name: name ?? 'Biến tốc theo phút',
        reps: int.parse(byMin.group(1)!),
        workSec: int.parse(byMin.group(2)!) * 60,
        restSec: int.parse(byMin.group(3)!) * 60,
      );
    }
    return presets[1];
  }
}

// =====================================================================
// Kết quả từng đoạn (lưu cùng buổi chạy)
// =====================================================================

class IntervalResult {
  const IntervalResult({
    required this.kind,
    required this.rep,
    required this.seconds,
    required this.meters,
  });

  final IntervalKind kind;
  final int rep;
  final int seconds;
  final double meters;

  /// Pace của đoạn (giây/km), null nếu quá ngắn.
  double? get pace => meters < 20 ? null : seconds / (meters / 1000);

  Map<String, dynamic> toJson() => {
        'k': kind.name,
        'r': rep,
        's': seconds,
        'm': double.parse(meters.toStringAsFixed(1)),
      };

  factory IntervalResult.fromJson(Map<String, dynamic> j) => IntervalResult(
        kind: IntervalKind.values.firstWhere((k) => k.name == j['k'],
            orElse: () => IntervalKind.work),
        rep: (j['r'] as num?)?.toInt() ?? 0,
        seconds: (j['s'] as num?)?.toInt() ?? 0,
        meters: (j['m'] as num?)?.toDouble() ?? 0,
      );
}

// =====================================================================
// Điều khiển trong lúc chạy
// =====================================================================

/// Theo dõi buổi chạy, chuyển đoạn đúng lúc, đọc hướng dẫn và rung.
class IntervalController extends ChangeNotifier {
  IntervalController._();
  static final IntervalController instance = IntervalController._();

  IntervalWorkout? workout;
  List<IntervalStep> _steps = [];
  int index = 0;
  final List<IntervalResult> results = [];
  bool finished = false;

  Duration _stepStartTime = Duration.zero;
  double _stepStartDist = 0;
  int _lastCountdown = -1;
  bool _halfSaid = false;
  bool _near50Said = false;
  DateTime? _lastPaceNag;
  bool _listening = false;

  bool get active => workout != null;
  IntervalStep? get step =>
      (!active || finished || index >= _steps.length) ? null : _steps[index];
  IntervalStep? get nextStep =>
      index + 1 < _steps.length ? _steps[index + 1] : null;
  int get totalReps => workout?.reps ?? 0;

  RunTracker get _t => RunTracker.instance;

  /// Thời gian đã chạy trong đoạn hiện tại.
  Duration get stepElapsed => _t.elapsed - _stepStartTime;
  double get stepDistance => _t.distance - _stepStartDist;

  /// Còn lại bao nhiêu (giây hoặc mét).
  double get remaining {
    final s = step;
    if (s == null) return 0;
    return s.byDistance
        ? math.max(0.0, s.meters! - stepDistance)
        : math.max(0.0, s.seconds! - stepElapsed.inMilliseconds / 1000);
  }

  /// Tiến độ đoạn hiện tại 0..1
  double get stepProgress {
    final s = step;
    if (s == null) return 1;
    final v = s.byDistance
        ? stepDistance / s.meters!
        : stepElapsed.inMilliseconds / 1000 / s.seconds!;
    return v.clamp(0.0, 1.0).toDouble();
  }

  /// Pace của đoạn hiện tại (giây/km).
  double? get stepPace {
    final d = stepDistance;
    if (d < 30) return null;
    return stepElapsed.inMilliseconds / 1000 / (d / 1000);
  }

  void start(IntervalWorkout w) {
    workout = w;
    _steps = w.steps;
    index = 0;
    results.clear();
    finished = false;
    _beginStep(announceWorkout: true);
    if (!_listening) {
      _listening = true;
      _t.addListener(_onTick);
    }
    notifyListeners();
  }

  /// Bỏ qua đoạn hiện tại (nút "Bỏ qua").
  void skip() {
    if (step == null) return;
    _finishStep();
  }

  void clear() {
    workout = null;
    _steps = [];
    results.clear();
    finished = false;
    _t.simBoost = 0;
    notifyListeners();
  }

  /// Gắn kết quả vào buổi chạy trước khi lưu, rồi dọn dẹp.
  void finishInto(RunSession session) {
    if (!active) return;
    // ghi nốt đoạn đang dở (nếu đã chạy được một chút)
    final s = step;
    if (s != null && stepElapsed.inSeconds >= 10) {
      results.add(IntervalResult(
        kind: s.kind,
        rep: s.rep,
        seconds: stepElapsed.inSeconds,
        meters: stepDistance,
      ));
    }
    session.intervals = List.of(results);
    session.intervalName = workout!.name;
    clear();
  }

  void _say(String text) => VoiceService.instance.speak(text);

  void _beginStep({bool announceWorkout = false}) {
    _stepStartTime = _t.elapsed;
    _stepStartDist = _t.distance;
    _lastCountdown = -1;
    _halfSaid = false;
    _near50Said = false;
    _lastPaceNag = null;

    final s = step;
    // Chế độ demo: đoạn nhanh chạy nhanh hơn, hồi sức đi chậm hơn
    _t.simBoost = switch (s?.kind) {
      IntervalKind.work => 1.4,
      IntervalKind.rest => -1.3,
      IntervalKind.cooldown => -0.8,
      _ => 0.0,
    };
    if (s == null) return;

    final w = workout!;
    final target = s.byDistance ? '${s.meters!.round()} mét' : _spoken(s.seconds!);
    String text = switch (s.kind) {
      IntervalKind.warmup => 'Khởi động $target, chạy thật nhẹ nhàng.',
      IntervalKind.work => s.rep == w.reps
          ? 'Lần cuối cùng! Tăng tốc $target. Cố lên!'
          : 'Lần ${s.rep} trên ${w.reps}. Tăng tốc $target!',
      IntervalKind.rest => 'Chậm lại. Hồi sức $target.',
      IntervalKind.cooldown => 'Hoàn thành phần chính! Thả lỏng $target.',
    };
    if (announceWorkout) text = 'Bài ${w.name}. $text';
    _say(text);
    _buzz(s.kind == IntervalKind.work ? 3 : 2);
  }

  Future<void> _buzz(int times) async {
    for (var i = 0; i < times; i++) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 180));
    }
  }

  void _finishStep() {
    final s = step;
    if (s == null) return;
    results.add(IntervalResult(
      kind: s.kind,
      rep: s.rep,
      seconds: stepElapsed.inSeconds,
      meters: stepDistance,
    ));
    // Báo pace sau mỗi đoạn nhanh
    if (s.kind == IntervalKind.work) {
      final p = stepPace;
      if (p != null) {
        final t = p.round();
        _say('Lần ${s.rep}: pace ${t ~/ 60} phút ${t % 60}.');
      }
    }
    index++;
    if (index >= _steps.length) {
      finished = true;
      _t.simBoost = 0;
      _say('Hoàn thành bài biến tốc! Bạn có thể bấm dừng để lưu buổi chạy.');
      _buzz(4);
      notifyListeners();
      return;
    }
    // đợi câu báo pace đọc xong một chút rồi mới báo đoạn mới
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (active) _announceCurrent();
    });
    _beginStepSilently();
  }

  /// Bắt đầu đoạn mới (tính giờ ngay), câu thông báo đọc sau.
  void _beginStepSilently() {
    final saySoon = step;
    _stepStartTime = _t.elapsed;
    _stepStartDist = _t.distance;
    _lastCountdown = -1;
    _halfSaid = false;
    _near50Said = false;
    _lastPaceNag = null;
    _t.simBoost = switch (saySoon?.kind) {
      IntervalKind.work => 1.4,
      IntervalKind.rest => -1.3,
      IntervalKind.cooldown => -0.8,
      _ => 0.0,
    };
    notifyListeners();
  }

  void _announceCurrent() {
    final s = step;
    if (s == null) return;
    final w = workout!;
    final target = s.byDistance ? '${s.meters!.round()} mét' : _spoken(s.seconds!);
    _say(switch (s.kind) {
      IntervalKind.warmup => 'Khởi động $target.',
      IntervalKind.work => s.rep == w.reps
          ? 'Lần cuối cùng! Tăng tốc $target. Cố lên!'
          : 'Lần ${s.rep} trên ${w.reps}. Tăng tốc $target!',
      IntervalKind.rest => 'Chậm lại. Hồi sức $target.',
      IntervalKind.cooldown => 'Hoàn thành phần chính! Thả lỏng $target.',
    });
    _buzz(s.kind == IntervalKind.work ? 3 : 2);
  }

  void _onTick() {
    if (!active) return;
    if (_t.status == RunStatus.idle) return;
    final s = step;
    if (s == null || _t.status != RunStatus.running) {
      notifyListeners();
      return;
    }

    if (remaining <= 0) {
      _finishStep();
      return;
    }

    if (s.byDistance) {
      // còn 50 m
      if (!_near50Said && s.meters! >= 200 && remaining <= 50) {
        _near50Said = true;
        _say('Còn 50 mét!');
      }
    } else {
      // đếm ngược 3‑2‑1 (chỉ khi chạy thật / demo tốc độ thường)
      final left = remaining.ceil();
      if (_t.simSpeed == 1 && left <= 3 && left >= 1 && left != _lastCountdown) {
        _lastCountdown = left;
        _say('$left');
      }
    }

    // nửa chặng đoạn nhanh dài
    final long = s.byDistance ? s.meters! >= 400 : s.seconds! >= 120;
    if (s.kind == IntervalKind.work && long && !_halfSaid &&
        stepProgress >= 0.5) {
      _halfSaid = true;
      _say('Nửa chặng rồi, giữ vững nhịp!');
    }

    // nhắc tốc độ nếu chậm hơn mục tiêu
    final target = workout?.targetPace;
    if (s.kind == IntervalKind.work && target != null &&
        stepElapsed.inSeconds >= 20) {
      final p = _t.currentPace;
      final now = DateTime.now();
      final canNag = _lastPaceNag == null ||
          now.difference(_lastPaceNag!) > const Duration(seconds: 30);
      if (p != null && p > target + 20 && canNag) {
        _lastPaceNag = now;
        _say('Nhanh lên một chút!');
      }
    }
    notifyListeners();
  }
}
