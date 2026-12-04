import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import '../theme/app_colors.dart';
import 'route_store.dart';
import 'run_history.dart';
import 'step_service.dart';

// =====================================================================
//  THỬ THÁCH
// =====================================================================

enum ChallengeKind { singleRun, monthlyKm, streak, fastRun }

class ChallengeDef {
  const ChallengeDef({
    required this.id,
    required this.title,
    required this.desc,
    required this.icon,
    required this.color,
    required this.kind,
    required this.target,
  });

  final String id;
  final String title;
  final String desc;
  final IconData icon;
  final Color color;
  final ChallengeKind kind;

  /// singleRun/monthlyKm: mét · streak: ngày · fastRun: giây cho 5 km
  final double target;
}

/// Tiến độ một thử thách đang tham gia.
class ChallengeProgress {
  const ChallengeProgress({
    required this.def,
    required this.fraction,
    required this.text,
    required this.done,
    required this.target,
  });
  final ChallengeDef def;
  final double fraction;
  final String text;
  final bool done;
  final double target;
}

// =====================================================================
//  HUY CHƯƠNG
// =====================================================================

class MedalDef {
  const MedalDef(this.id, this.title, this.desc, this.icon, this.color);
  final String id;
  final String title;
  final String desc;
  final IconData icon;
  final Color color;
}

class EarnedMedal {
  const EarnedMedal(this.def, this.date);
  final MedalDef def;
  final DateTime? date; // null = chưa đạt
  bool get earned => date != null;
}

/// Thử thách, huy chương, chuỗi ngày — đều tính lại từ lịch sử chạy và bước
/// chân, nên luôn khớp dữ liệu (kể cả khi đăng nhập trên máy khác).
class ChallengeService extends ChangeNotifier {
  ChallengeService._() {
    // tính lại khi dữ liệu nguồn thay đổi
    for (final l in [
      RunHistory.instance,
      StepService.instance,
      RouteStore.instance,
      AppState.instance,
    ]) {
      l.addListener(notifyListeners);
    }
  }
  static final ChallengeService instance = ChallengeService._();

  // ----------------------- Danh mục -----------------------

  static List<ChallengeDef> get catalog => [
    ChallengeDef(
      id: 'c_5k',
      title: 'Chạy 5K',
      desc: 'Hoàn thành một buổi chạy dài ít nhất 5 km.',
      icon: Icons.directions_run_rounded,
      color: AppColors.lime,
      kind: ChallengeKind.singleRun,
      target: 5000,
    ),
    ChallengeDef(
      id: 'c_10k',
      title: 'Chạy 10K',
      desc: 'Hoàn thành một buổi chạy dài ít nhất 10 km.',
      icon: Icons.bolt_rounded,
      color: Color(0xFF38BDF8),
      kind: ChallengeKind.singleRun,
      target: 10000,
    ),
    ChallengeDef(
      id: 'c_21k',
      title: 'Bán marathon',
      desc: 'Chinh phục 21,1 km trong một buổi chạy.',
      icon: Icons.emoji_events_rounded,
      color: AppColors.zone4,
      kind: ChallengeKind.singleRun,
      target: 21097,
    ),
    ChallengeDef(
      id: 'c_month',
      title: 'Tổng km tháng này',
      desc: 'Cộng dồn quãng đường chạy trong tháng.',
      icon: Icons.calendar_month_rounded,
      color: Color(0xFF8B5CF6),
      kind: ChallengeKind.monthlyKm,
      target: 50000,
    ),
    ChallengeDef(
      id: 'c_streak7',
      title: 'Chuỗi 7 ngày',
      desc: '7 ngày liên tiếp có chạy ≥ 1 km hoặc đạt mục tiêu bước.',
      icon: Icons.local_fire_department_rounded,
      color: AppColors.coral,
      kind: ChallengeKind.streak,
      target: 7,
    ),
    ChallengeDef(
      id: 'c_sub30',
      title: '5K dưới 30 phút',
      desc: 'Chạy 5 km đầu tiên của một buổi trong dưới 30 phút.',
      icon: Icons.timer_rounded,
      color: Color(0xFF22C55E),
      kind: ChallengeKind.fastRun,
      target: 1800,
    ),
  ];

  static ChallengeDef? defById(String id) {
    for (final c in catalog) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// id → (ngày tham gia, mục tiêu riêng nếu có)
  final Map<String, (DateTime, double?)> _joined = {};

  bool isJoined(String id) => _joined.containsKey(id);

  void join(String id, {double? target}) {
    _joined[id] = (DateTime.now(), target);
    notifyListeners();
  }

  void leave(String id) {
    _joined.remove(id);
    notifyListeners();
  }

  List<ChallengeProgress> get joinedProgress => [
        for (final c in catalog)
          if (_joined.containsKey(c.id)) progressOf(c),
      ];

  ChallengeProgress progressOf(ChallengeDef c) {
    final (joinedAt, customTarget) = _joined[c.id] ?? (DateTime(2000), null);
    final target = customTarget ?? c.target;
    final runs = RunHistory.instance.allOldestFirst;
    // thử thách chạy tính các buổi từ lúc tham gia (lùi 1 ngày cho dễ demo)
    final since = joinedAt.subtract(const Duration(days: 1));
    final runsSince = runs.where((r) => r.startTime.isAfter(since));

    switch (c.kind) {
      case ChallengeKind.singleRun:
        final best =
            runsSince.fold<double>(0, (m, r) => math.max(m, r.distance));
        return ChallengeProgress(
          def: c,
          target: target,
          fraction: (best / target).clamp(0.0, 1.0).toDouble(),
          done: best >= target,
          text: 'Dài nhất ${_km(best)} / ${_km(target)} km',
        );
      case ChallengeKind.monthlyKm:
        final m = RunHistory.instance.distanceThisMonth;
        return ChallengeProgress(
          def: c,
          target: target,
          fraction: (m / target).clamp(0.0, 1.0).toDouble(),
          done: m >= target,
          text: '${_km(m)} / ${_km(target)} km tháng ${DateTime.now().month}',
        );
      case ChallengeKind.streak:
        final s = currentStreak;
        return ChallengeProgress(
          def: c,
          target: target,
          fraction: (s / target).clamp(0.0, 1.0).toDouble(),
          done: s >= target,
          text: '$s / ${target.round()} ngày liên tiếp',
        );
      case ChallengeKind.fastRun:
        final best = runsSince
            .map(first5kSeconds)
            .whereType<int>()
            .fold<int?>(null, (m, t) => m == null ? t : math.min(m, t));
        return ChallengeProgress(
          def: c,
          target: target,
          fraction: best == null
              ? 0
              : (target / best).clamp(0.0, 1.0).toDouble(),
          done: best != null && best <= target,
          text: best == null
              ? 'Chưa có buổi chạy 5 km'
              : 'Tốt nhất ${_mmss(best)} / mục tiêu ${_mmss(target.round())}',
        );
    }
  }

  /// Thời gian (giây) chạy 5 km đầu tiên của buổi chạy, null nếu chưa tới 5 km.
  static int? first5kSeconds(RunSession r) {
    if (r.splits.length < 5) return null;
    return r.splits.take(5).fold<int>(0, (s, d) => s + d.inSeconds);
  }

  // ----------------------- Chuỗi ngày -----------------------

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Các ngày "hoạt động": chạy ≥ 1 km, hoặc đạt mục tiêu bước.
  Set<String> get activeDays {
    final perDay = <String, double>{};
    for (final r in RunHistory.instance.allOldestFirst) {
      final k = _key(r.startTime);
      perDay[k] = (perDay[k] ?? 0) + r.distance;
    }
    final days = {
      for (final e in perDay.entries)
        if (e.value >= 1000) e.key,
    };
    final goal = AppState.instance.dailyStepGoal;
    final now = DateTime.now();
    final steps = StepService.instance.lastDays(120);
    for (var i = 0; i < steps.length; i++) {
      if (steps[i] >= goal) {
        days.add(_key(DateTime(now.year, now.month, now.day - (119 - i))));
      }
    }
    return days;
  }

  bool isActive(DateTime d) => activeDays.contains(_key(d));

  /// Chuỗi hiện tại. Hôm nay chưa hoạt động thì vẫn giữ chuỗi tính tới hôm qua.
  int get currentStreak {
    final active = activeDays;
    final now = DateTime.now();
    var d = DateTime(now.year, now.month, now.day);
    if (!active.contains(_key(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (active.contains(_key(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// Chuỗi dài nhất trong 1 năm qua, kèm ngày đạt mốc [3, 7, 30].
  (int, Map<int, DateTime>) _streakHistory() {
    final active = activeDays;
    final now = DateTime.now();
    var best = 0;
    var run = 0;
    final reached = <int, DateTime>{};
    for (var i = 365; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      if (active.contains(_key(d))) {
        run++;
        for (final m in const [3, 7, 30]) {
          if (run == m) reached.putIfAbsent(m, () => d);
        }
        best = math.max(best, run);
      } else {
        run = 0;
      }
    }
    return (best, reached);
  }

  int get bestStreak => _streakHistory().$1;

  // ----------------------- Huy chương -----------------------

  static List<MedalDef> get medals => [
    MedalDef('m_first', 'Bước chạy đầu tiên', 'Hoàn thành buổi chạy đầu tiên.',
        Icons.flag_rounded, AppColors.lime),
    MedalDef('m_5k', 'Chinh phục 5K', 'Một buổi chạy từ 5 km trở lên.',
        Icons.directions_run_rounded, AppColors.lime),
    MedalDef('m_10k', 'Chinh phục 10K', 'Một buổi chạy từ 10 km trở lên.',
        Icons.bolt_rounded, Color(0xFF38BDF8)),
    MedalDef('m_21k', 'Bán marathon', 'Một buổi chạy từ 21,1 km trở lên.',
        Icons.emoji_events_rounded, AppColors.zone4),
    MedalDef('m_sub30', 'Tốc độ 5K', '5 km đầu tiên dưới 30 phút.',
        Icons.timer_rounded, Color(0xFF22C55E)),
    MedalDef('m_streak3', 'Khởi động', 'Chuỗi 3 ngày hoạt động liên tiếp.',
        Icons.local_fire_department_outlined, AppColors.zone4),
    MedalDef('m_streak7', 'Bền bỉ', 'Chuỗi 7 ngày hoạt động liên tiếp.',
        Icons.local_fire_department_rounded, AppColors.coral),
    MedalDef('m_streak30', 'Thói quen thép', 'Chuỗi 30 ngày liên tiếp.',
        Icons.whatshot_rounded, Color(0xFFEF4444)),
    MedalDef('m_month50', '50 km một tháng', 'Tổng 50 km trong một tháng.',
        Icons.calendar_month_rounded, Color(0xFF8B5CF6)),
    MedalDef('m_total100', 'Câu lạc bộ 100 km', 'Tổng cộng 100 km đã chạy.',
        Icons.military_tech_rounded, Color(0xFFFACC15)),
    MedalDef('m_early', 'Chim sớm', 'Bắt đầu chạy trước 6 giờ sáng.',
        Icons.wb_twilight_rounded, Color(0xFFFB923C)),
    MedalDef('m_night', 'Cú đêm', 'Bắt đầu chạy sau 21 giờ.',
        Icons.nightlight_round, Color(0xFF818CF8)),
    MedalDef('m_steps20k', 'Đôi chân không mỏi', 'Một ngày đi 20.000 bước.',
        Icons.directions_walk_rounded, Color(0xFF2DD4BF)),
    MedalDef('m_explorer', 'Nhà thám hiểm', 'Lưu 5 cung đường.',
        Icons.explore_rounded, Color(0xFF38BDF8)),
  ];

  /// Tất cả huy chương kèm ngày đạt (null nếu chưa đạt).
  List<EarnedMedal> get allMedals {
    final runs = RunHistory.instance.allOldestFirst;
    final dates = <String, DateTime>{};
    void mark(String id, DateTime d) => dates.putIfAbsent(id, () => d);

    var total = 0.0;
    final monthTotals = <String, double>{};
    for (final r in runs) {
      final t = r.startTime;
      mark('m_first', t);
      if (r.distance >= 5000) mark('m_5k', t);
      if (r.distance >= 10000) mark('m_10k', t);
      if (r.distance >= 21097) mark('m_21k', t);
      final f5 = first5kSeconds(r);
      if (f5 != null && f5 <= 1800) mark('m_sub30', t);
      if (t.hour < 6) mark('m_early', t);
      if (t.hour >= 21) mark('m_night', t);
      total += r.distance;
      if (total >= 100000) mark('m_total100', t);
      final mk = '${t.year}-${t.month}';
      monthTotals[mk] = (monthTotals[mk] ?? 0) + r.distance;
      if (monthTotals[mk]! >= 50000) mark('m_month50', t);
    }

    final (_, streaks) = _streakHistory();
    if (streaks[3] != null) mark('m_streak3', streaks[3]!);
    if (streaks[7] != null) mark('m_streak7', streaks[7]!);
    if (streaks[30] != null) mark('m_streak30', streaks[30]!);

    final steps = StepService.instance.lastDays(120);
    final now = DateTime.now();
    for (var i = 0; i < steps.length; i++) {
      if (steps[i] >= 20000) {
        mark('m_steps20k', DateTime(now.year, now.month, now.day - (119 - i)));
        break;
      }
    }

    final routes = [...RouteStore.instance.routes]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (routes.length >= 5) mark('m_explorer', routes[4].createdAt);

    return [for (final m in medals) EarnedMedal(m, dates[m.id])];
  }

  int get earnedCount => allMedals.where((m) => m.earned).length;

  /// Huy chương đã xem (để chỉ chúc mừng huy chương MỚI một lần).
  final Set<String> _seenMedals = {};

  /// Trả về huy chương mới đạt (chưa chúc mừng) rồi đánh dấu đã xem.
  List<MedalDef> popNewMedals() {
    final fresh = [
      for (final m in allMedals)
        if (m.earned && !_seenMedals.contains(m.def.id)) m.def,
    ];
    if (fresh.isNotEmpty) {
      _seenMedals.addAll(fresh.map((m) => m.id));
      notifyListeners();
    }
    return fresh;
  }

  /// Lần đầu mở app sau khi cập nhật: coi các huy chương đã có là đã xem,
  /// để không chúc mừng dồn dập.
  void markAllSeenIfFirstTime() {
    if (_seenMedals.isNotEmpty) return;
    _seenMedals.addAll(allMedals.where((m) => m.earned).map((m) => m.def.id));
    _seenMedals.add('_init');
    notifyListeners();
  }

  // ----------------------- Lưu / nạp -----------------------

  Map<String, dynamic> toJson() => {
        'joined': {
          for (final e in _joined.entries)
            e.key: {
              'at': e.value.$1.toIso8601String(),
              if (e.value.$2 != null) 'target': e.value.$2,
            },
        },
        'seen': _seenMedals.toList(),
      };

  void loadJson(Map<String, dynamic> j, {bool merge = false}) {
    if (!merge) {
      _joined.clear();
      _seenMedals.clear();
    }
    (j['joined'] as Map<String, dynamic>? ?? {}).forEach((k, v) {
      final m = v as Map<String, dynamic>;
      _joined.putIfAbsent(
        k,
        () => (
          DateTime.tryParse(m['at'] as String? ?? '') ?? DateTime.now(),
          (m['target'] as num?)?.toDouble(),
        ),
      );
    });
    _seenMedals.addAll((j['seen'] as List? ?? const []).cast<String>());
    notifyListeners();
  }

  void clear() {
    _joined.clear();
    _seenMedals.clear();
    notifyListeners();
  }

  static String _km(double m) =>
      (m / 1000).toStringAsFixed(m >= 10000 ? 0 : 1).replaceAll('.', ',');

  static String _mmss(int s) =>
      '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
