import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import '../theme/app_colors.dart';
import 'health_log.dart';
import 'run_history.dart';

// =====================================================================
// Loại bài tập
// =====================================================================

enum WorkoutType {
  easy('Chạy nhẹ', Icons.directions_run_rounded, false),
  walkRun('Chạy – đi bộ', Icons.transfer_within_a_station_rounded, false),
  walk('Đi bộ nhanh', Icons.directions_walk_rounded, false),
  interval('Chạy biến tốc', Icons.bolt_rounded, true),
  tempo('Chạy tempo', Icons.speed_rounded, true),
  long('Chạy dài', Icons.route_rounded, true),
  race('Ngày thử thách', Icons.emoji_events_rounded, true);

  const WorkoutType(this.label, this.icon, this.hard);
  final String label;
  final IconData icon;

  /// Bài nặng: điểm Sẵn sàng thấp thì nên đổi sang bài nhẹ.
  final bool hard;

  /// Vùng nhịp tim gợi ý.
  String get zone => switch (this) {
        WorkoutType.walk => 'Zone 1–2',
        WorkoutType.walkRun || WorkoutType.easy || WorkoutType.long =>
          'Zone 2',
        WorkoutType.tempo => 'Zone 3–4',
        WorkoutType.interval => 'Zone 4–5',
        WorkoutType.race => 'Zone 3–5',
      };

  Color get color => switch (this) {
        WorkoutType.walk => AppColors.zone1,
        WorkoutType.walkRun || WorkoutType.easy => AppColors.zone2,
        WorkoutType.long => AppColors.lime,
        WorkoutType.tempo => AppColors.zone4,
        WorkoutType.interval || WorkoutType.race => AppColors.coral,
      };
}

/// Mẫu một buổi tập trong giáo án (chưa gắn ngày).
class _W {
  const _W(this.type, {this.min, this.km, this.desc = ''});
  final WorkoutType type;
  final int? min;
  final double? km;
  final String desc;
}

/// Một buổi tập đã xếp lịch.
class PlanWorkout {
  PlanWorkout({
    required this.id,
    required this.week,
    required this.date,
    required this.type,
    this.minutes,
    this.meters,
    required this.desc,
  });

  final String id;

  /// Tuần thứ mấy (0 = tuần đầu).
  final int week;
  final DateTime date;
  final WorkoutType type;
  final int? minutes;
  final double? meters;
  final String desc;

  /// "25 phút" hoặc "5 km"
  String get target {
    if (meters != null) {
      final km = meters! / 1000;
      final s = km == km.roundToDouble()
          ? km.toStringAsFixed(0)
          : km.toStringAsFixed(1).replaceAll('.', ',');
      return '$s km';
    }
    return '$minutes phút';
  }

  String get title => '${type.label} $target';

  /// Buổi chạy có đủ để tính là hoàn thành bài này không (≥ 80% mục tiêu).
  bool satisfiedBy(RunSession r) {
    if (meters != null) return r.distance >= meters! * 0.8;
    return r.duration.inSeconds >= minutes! * 60 * 0.8;
  }
}

enum WorkoutStatus { done, rest, skipped, missed, today, upcoming }

// =====================================================================
// Giáo án mẫu
// =====================================================================

class PlanTemplate {
  const PlanTemplate(this.title, this.summary, this.weeks, this.extra);
  final String title;
  final String summary;

  /// Mỗi tuần 3 buổi: A, B, C (C thường là buổi dài, xếp vào Chủ nhật).
  final List<List<_W>> weeks;

  /// Buổi thứ 4 thêm vào khi chọn 4 buổi/tuần.
  final _W Function(int week) extra;

  static PlanTemplate of(RunGoal g) => switch (g) {
        RunGoal.run5k => _plan5k,
        RunGoal.run10k => _plan10k,
        RunGoal.loseWeight => _planLose,
        RunGoal.stayHealthy => _planHealthy,
      };
}

const _e = WorkoutType.easy;
const _wr = WorkoutType.walkRun;
const _wk = WorkoutType.walk;
const _iv = WorkoutType.interval;
const _tp = WorkoutType.tempo;
const _lg = WorkoutType.long;
const _rc = WorkoutType.race;

const _warm = 'Khởi động 5 phút đi bộ nhanh, kết thúc bằng 5 phút đi bộ thả lỏng.';

final _plan5k = PlanTemplate(
  'Chinh phục 5K',
  '8 tuần từ chạy – đi bộ xen kẽ đến chạy liền 5 km.',
  const [
    [
      _W(_wr, min: 20, desc: '1 phút chạy chậm – 2 phút đi bộ, lặp lại 7 lần. $_warm'),
      _W(_wr, min: 20, desc: '1 phút chạy chậm – 2 phút đi bộ, lặp lại 7 lần.'),
      _W(_wr, min: 25, desc: '1 phút chạy – 1 phút đi bộ. Đừng lo về tốc độ, chỉ cần đều.'),
    ],
    [
      _W(_wr, min: 25, desc: '2 phút chạy – 1 phút đi bộ, lặp lại 8 lần.'),
      _W(_e, min: 15, desc: 'Chạy liền thật chậm, nói chuyện được là đúng tốc độ.'),
      _W(_wr, min: 25, desc: '3 phút chạy – 1 phút đi bộ.'),
    ],
    [
      _W(_e, min: 20, desc: 'Chạy nhẹ liền 20 phút ở Zone 2.'),
      _W(_wr, min: 30, desc: '4 phút chạy – 1 phút đi bộ, lặp lại 6 lần.'),
      _W(_lg, km: 2.5, desc: 'Buổi dài đầu tiên: chạy chậm hết 2,5 km, mệt thì đi bộ 1 phút.'),
    ],
    [
      _W(_e, min: 20, desc: 'Chạy nhẹ Zone 2.'),
      _W(_iv, min: 25, desc: '10 phút chạy nhẹ, rồi 6 × 200 m chạy nhanh, nghỉ đi bộ 1 phút giữa mỗi lần.'),
      _W(_lg, km: 3, desc: 'Chạy chậm đều 3 km.'),
    ],
    [
      _W(_e, min: 25, desc: 'Chạy nhẹ Zone 2.'),
      _W(_tp, min: 25, desc: '10 phút nhẹ + 8 phút tempo (hơi khó nói chuyện) + 5 phút nhẹ.'),
      _W(_lg, km: 3.5, desc: 'Chạy chậm đều 3,5 km.'),
    ],
    [
      _W(_e, min: 25, desc: 'Chạy nhẹ Zone 2.'),
      _W(_iv, min: 30, desc: '10 phút nhẹ, rồi 6 × 400 m nhanh, nghỉ chạy chậm 90 giây.'),
      _W(_lg, km: 4, desc: 'Chạy chậm đều 4 km.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
      _W(_tp, min: 30, desc: '10 phút nhẹ + 12 phút tempo + 5 phút nhẹ.'),
      _W(_lg, km: 4.5, desc: 'Chạy chậm đều 4,5 km — gần tới đích rồi!'),
    ],
    [
      _W(_e, min: 20, desc: 'Chạy nhẹ, giữ sức cho cuối tuần.'),
      _W(_e, min: 15, desc: 'Chạy nhẹ kèm 4 lần tăng tốc 20 giây.'),
      _W(_rc, km: 5, desc: 'Ngày thử thách 5K! Bắt đầu chậm, tăng dần ở km cuối.'),
    ],
  ],
  (w) => _W(_e, min: (15 + 2 * w).clamp(15, 30).toInt(), desc: 'Buổi chạy nhẹ thêm, rất chậm.'),
);

final _plan10k = PlanTemplate(
  'Chinh phục 10K',
  '10 tuần, dành cho người đã chạy được 5 km.',
  const [
    [
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
      _W(_iv, min: 35, desc: '10 phút nhẹ, 6 × 400 m nhanh, nghỉ chạy chậm 90 giây.'),
      _W(_lg, km: 5, desc: 'Chạy dài chậm 5 km.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
      _W(_tp, min: 35, desc: '10 phút nhẹ + 15 phút tempo + 10 phút nhẹ.'),
      _W(_lg, km: 6, desc: 'Chạy dài chậm 6 km.'),
    ],
    [
      _W(_e, min: 35, desc: 'Chạy nhẹ Zone 2.'),
      _W(_iv, min: 40, desc: '10 phút nhẹ, 5 × 800 m nhanh, nghỉ 2 phút.'),
      _W(_lg, km: 6.5, desc: 'Chạy dài chậm 6,5 km.'),
    ],
    [
      _W(_e, min: 30, desc: 'Tuần hồi phục: chạy nhẹ.'),
      _W(_e, min: 30, desc: 'Tuần hồi phục: chạy nhẹ.'),
      _W(_lg, km: 5, desc: 'Chạy dài nhẹ 5 km.'),
    ],
    [
      _W(_e, min: 35, desc: 'Chạy nhẹ Zone 2.'),
      _W(_tp, min: 40, desc: '10 phút nhẹ + 20 phút tempo + 10 phút nhẹ.'),
      _W(_lg, km: 7, desc: 'Chạy dài chậm 7 km.'),
    ],
    [
      _W(_e, min: 40, desc: 'Chạy nhẹ Zone 2.'),
      _W(_iv, min: 45, desc: '10 phút nhẹ, 6 × 800 m nhanh, nghỉ 2 phút.'),
      _W(_lg, km: 8, desc: 'Chạy dài chậm 8 km.'),
    ],
    [
      _W(_e, min: 40, desc: 'Chạy nhẹ Zone 2.'),
      _W(_tp, min: 45, desc: '10 phút nhẹ + 25 phút tempo + 10 phút nhẹ.'),
      _W(_lg, km: 8.5, desc: 'Chạy dài chậm 8,5 km.'),
    ],
    [
      _W(_e, min: 30, desc: 'Tuần hồi phục: chạy nhẹ.'),
      _W(_iv, min: 40, desc: '10 phút nhẹ, 4 × 1 km ở pace mục tiêu 10K, nghỉ 2 phút.'),
      _W(_lg, km: 6, desc: 'Chạy dài nhẹ 6 km.'),
    ],
    [
      _W(_e, min: 40, desc: 'Chạy nhẹ Zone 2.'),
      _W(_tp, min: 40, desc: '10 phút nhẹ + 20 phút tempo + 10 phút nhẹ.'),
      _W(_lg, km: 9, desc: 'Buổi dài nhất: 9 km chậm đều.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy nhẹ, giữ sức.'),
      _W(_e, min: 20, desc: 'Chạy nhẹ kèm 4 lần tăng tốc 20 giây.'),
      _W(_rc, km: 10, desc: 'Ngày thử thách 10K! 5 km đầu chậm hơn dự định, 5 km sau tăng dần.'),
    ],
  ],
  (w) => _W(_e, min: (25 + 2 * w).clamp(25, 40).toInt(), desc: 'Buổi chạy nhẹ thêm.'),
);

final _planLose = PlanTemplate(
  'Giảm cân bền vững',
  '8 tuần tăng dần thời gian vận động, chủ yếu ở Zone 2 để đốt mỡ.',
  const [
    [
      _W(_wr, min: 25, desc: '1 phút chạy chậm – 2 phút đi bộ nhanh.'),
      _W(_wk, min: 30, desc: 'Đi bộ nhanh liên tục, hơi thở gấp nhưng vẫn nói chuyện được.'),
      _W(_wr, min: 25, desc: '1 phút chạy chậm – 2 phút đi bộ nhanh.'),
    ],
    [
      _W(_wr, min: 30, desc: '2 phút chạy chậm – 2 phút đi bộ.'),
      _W(_wk, min: 35, desc: 'Đi bộ nhanh liên tục.'),
      _W(_wr, min: 30, desc: '2 phút chạy chậm – 1 phút đi bộ.'),
    ],
    [
      _W(_e, min: 20, desc: 'Chạy thật chậm liền 20 phút.'),
      _W(_wk, min: 40, desc: 'Đi bộ nhanh liên tục.'),
      _W(_wr, min: 35, desc: '4 phút chạy – 1 phút đi bộ.'),
    ],
    [
      _W(_e, min: 25, desc: 'Chạy chậm Zone 2.'),
      _W(_wk, min: 40, desc: 'Đi bộ nhanh, có thể chọn đường có dốc.'),
      _W(_e, min: 30, desc: 'Chạy chậm Zone 2.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy chậm Zone 2.'),
      _W(_iv, min: 30, desc: '10 phút nhẹ, 8 × (1 phút nhanh – 2 phút chậm).'),
      _W(_e, min: 35, desc: 'Chạy chậm Zone 2.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy chậm Zone 2.'),
      _W(_wk, min: 45, desc: 'Đi bộ nhanh liên tục.'),
      _W(_lg, min: 45, desc: 'Buổi dài 45 phút, chậm đều, mệt thì đi bộ.'),
    ],
    [
      _W(_e, min: 35, desc: 'Chạy chậm Zone 2.'),
      _W(_iv, min: 35, desc: '10 phút nhẹ, 10 × (1 phút nhanh – 1 phút chậm).'),
      _W(_lg, min: 50, desc: 'Buổi dài 50 phút ở Zone 2.'),
    ],
    [
      _W(_e, min: 35, desc: 'Chạy chậm Zone 2.'),
      _W(_wk, min: 45, desc: 'Đi bộ nhanh liên tục.'),
      _W(_lg, min: 55, desc: 'Buổi dài 55 phút — tổng kết 8 tuần!'),
    ],
  ],
  (w) => const _W(_wk, min: 30, desc: 'Đi bộ nhanh thêm 30 phút.'),
);

final _planHealthy = PlanTemplate(
  'Khỏe mỗi tuần',
  'Chu kỳ 4 tuần nhẹ nhàng, giữ thói quen vận động đều đặn.',
  const [
    [
      _W(_e, min: 25, desc: 'Chạy nhẹ Zone 2.'),
      _W(_wk, min: 30, desc: 'Đi bộ nhanh.'),
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
      _W(_iv, min: 25, desc: '10 phút nhẹ, 6 × (1 phút nhanh – 2 phút chậm).'),
      _W(_e, min: 35, desc: 'Chạy nhẹ Zone 2.'),
    ],
    [
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
      _W(_wk, min: 40, desc: 'Đi bộ nhanh.'),
      _W(_lg, min: 40, desc: 'Chạy dài chậm 40 phút.'),
    ],
    [
      _W(_e, min: 25, desc: 'Tuần nhẹ: chạy thả lỏng.'),
      _W(_wk, min: 30, desc: 'Đi bộ nhanh.'),
      _W(_e, min: 30, desc: 'Chạy nhẹ Zone 2.'),
    ],
  ],
  (w) => const _W(_wk, min: 30, desc: 'Đi bộ nhanh thêm 30 phút.'),
);

// =====================================================================
// Dịch vụ giáo án
// =====================================================================

// =====================================================================
// Giáo án tự tạo
// =====================================================================

/// Một buổi do người dùng tự đặt (loại bài + mục tiêu theo phút hoặc km).
class PlanSlot {
  const PlanSlot({
    required this.type,
    required this.value,
    required this.byKm,
    this.note = '',
  });

  final WorkoutType type;

  /// Số phút hoặc số km (tùy [byKm]).
  final double value;
  final bool byKm;

  /// Ghi chú riêng; để trống thì dùng mô tả mặc định của loại bài.
  final String note;

  String get targetText => byKm ? '${_kmText(value)} km' : '${value.round()} phút';

  String get desc => note.trim().isEmpty ? defaultDesc(type) : note.trim();

  static String _kmText(double km) => km == km.roundToDouble()
      ? km.toStringAsFixed(0)
      : km.toStringAsFixed(1).replaceAll('.', ',');

  static String defaultDesc(WorkoutType t) => switch (t) {
        WorkoutType.easy =>
          'Chạy nhẹ ở Zone 2, nói chuyện được là đúng tốc độ.',
        WorkoutType.walkRun =>
          'Xen kẽ chạy chậm và đi bộ, ví dụ 2 phút chạy – 1 phút đi bộ.',
        WorkoutType.walk => 'Đi bộ nhanh liên tục, hơi thở gấp nhưng vẫn nói được.',
        WorkoutType.interval =>
          '10 phút chạy nhẹ, rồi xen kẽ đoạn chạy nhanh và đoạn chạy chậm hồi sức.',
        WorkoutType.tempo =>
          '10 phút nhẹ, giữa buổi chạy tempo (hơi khó nói chuyện), cuối buổi thả lỏng.',
        WorkoutType.long => 'Chạy dài chậm đều, mệt thì đi bộ 1 phút rồi chạy tiếp.',
        WorkoutType.race => 'Ngày thử thách! Bắt đầu chậm, tăng dần ở phần cuối.',
      };

  PlanSlot copyWith({WorkoutType? type, double? value, bool? byKm, String? note}) =>
      PlanSlot(
        type: type ?? this.type,
        value: value ?? this.value,
        byKm: byKm ?? this.byKm,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() =>
      {'type': type.name, 'value': value, 'km': byKm, 'note': note};

  factory PlanSlot.fromJson(Map<String, dynamic> j) => PlanSlot(
        type: WorkoutType.values.firstWhere((t) => t.name == j['type'],
            orElse: () => WorkoutType.easy),
        value: (j['value'] as num).toDouble(),
        byKm: j['km'] as bool? ?? false,
        note: j['note'] as String? ?? '',
      );
}

/// Giáo án người dùng tự tạo: lịch một tuần mẫu lặp lại [weeks] tuần,
/// mỗi tuần tăng khối lượng [progression]% (tuần thứ 4 mỗi chu kỳ là tuần hồi phục).
class CustomPlan {
  CustomPlan({
    required this.name,
    required this.weeks,
    required this.days,
    this.progression = 0,
  });

  String name;
  int weeks;

  /// Thứ (1 = T2 .. 7 = CN) → buổi tập.
  Map<int, PlanSlot> days;
  int progression;

  /// Hệ số khối lượng của tuần [w] (0-based).
  double factorOf(int w) {
    if (progression == 0) return 1;
    // Mỗi tuần thường tăng một bậc; tuần thứ 4, 8, 12... là tuần hồi phục,
    // lùi lại 2 bậc cho cơ thể thích nghi.
    var steps = 0;
    for (var i = 1; i <= w; i++) {
      if ((i + 1) % 4 != 0) steps++;
    }
    final recovery = (w + 1) % 4 == 0;
    final e = recovery ? math.max(0, steps - 2) : steps;
    return math.pow(1 + progression / 100, e).toDouble();
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'weeks': weeks,
        'prog': progression,
        'days': {for (final e in days.entries) '${e.key}': e.value.toJson()},
      };

  factory CustomPlan.fromJson(Map<String, dynamic> j) => CustomPlan(
        name: j['name'] as String? ?? 'Giáo án của tôi',
        weeks: (j['weeks'] as num?)?.toInt() ?? 4,
        progression: (j['prog'] as num?)?.toInt() ?? 0,
        days: {
          for (final e in (j['days'] as Map<String, dynamic>? ?? {}).entries)
            int.parse(e.key): PlanSlot.fromJson(e.value as Map<String, dynamic>),
        },
      );

  CustomPlan copy() => CustomPlan(
        name: name,
        weeks: weeks,
        progression: progression,
        days: Map.of(days),
      );

  /// Điền sẵn từ tuần đầu của một giáo án mẫu (để sửa tiếp).
  factory CustomPlan.fromTemplate(RunGoal g) {
    final t = PlanTemplate.of(g);
    const wd = [2, 4, 7];
    return CustomPlan(
      name: '${t.title} (của tôi)',
      weeks: t.weeks.length,
      progression: 5,
      days: {
        for (var i = 0; i < 3; i++)
          wd[i]: PlanSlot(
            type: t.weeks[0][i].type,
            value: t.weeks[0][i].km ?? t.weeks[0][i].min!.toDouble(),
            byKm: t.weeks[0][i].km != null,
            note: t.weeks[0][i].desc,
          ),
      },
    );
  }

  factory CustomPlan.empty() => CustomPlan(
        name: 'Giáo án của tôi',
        weeks: 6,
        progression: 5,
        days: {
          2: const PlanSlot(type: WorkoutType.easy, value: 25, byKm: false),
          4: const PlanSlot(type: WorkoutType.interval, value: 30, byKm: false),
          7: const PlanSlot(type: WorkoutType.long, value: 4, byKm: true),
        },
      );
}

/// Lời khuyên theo điểm Sẵn sàng cho bài hôm nay.
class ReadinessTip {
  const ReadinessTip(this.text, {this.suggestEasy = false, this.suggestRest = false});
  final String text;
  final bool suggestEasy;
  final bool suggestRest;
}

/// Giáo án tập luyện theo mục tiêu: lịch theo tuần, tự đánh dấu hoàn thành
/// khi buổi chạy đủ ≥ 80% mục tiêu, và điều chỉnh theo điểm Sẵn sàng.
class TrainingPlanService extends ChangeNotifier {
  TrainingPlanService._() {
    RunHistory.instance.addListener(_autoComplete);
    HealthLog.instance.addListener(notifyListeners);
  }
  static final TrainingPlanService instance = TrainingPlanService._();

  RunGoal? goal; // giáo án mẫu (null nếu tự tạo hoặc chưa có)

  /// Giáo án tự tạo (null nếu dùng giáo án mẫu).
  CustomPlan? custom;
  DateTime? startMonday;
  int daysPerWeek = 3;

  /// id bài → id buổi chạy ('' = tự đánh dấu tay).
  final Map<String, String> _done = {};
  final Set<String> _skipped = {};

  /// id bài → 'easy' (đổi sang chạy nhẹ) hoặc 'rest' (nghỉ hồi phục).
  final Map<String, String> _overrides = {};

  /// id bài → nội dung đã sửa tay.
  final Map<String, PlanSlot> _edits = {};

  List<PlanWorkout> _workouts = [];

  bool get hasPlan =>
      startMonday != null && (goal != null || custom != null);
  bool get isCustom => custom != null;
  PlanTemplate get template => PlanTemplate.of(goal!);
  String get title => custom?.name ?? template.title;
  int get totalWeeks =>
      !hasPlan ? 0 : (custom?.weeks ?? template.weeks.length);
  int get sessionsPerWeek => custom?.days.length ?? daysPerWeek;
  List<PlanWorkout> get workouts => _workouts;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime mondayOf(DateTime d) =>
      _day(d).subtract(Duration(days: d.weekday - 1));

  /// Thứ trong tuần của các buổi (1 = T2 .. 7 = CN). Buổi dài luôn vào CN.
  List<int> get _weekdays => daysPerWeek == 4 ? [1, 3, 5, 7] : [2, 4, 7];

  // ----------------------- Tạo / xóa -----------------------

  void create(RunGoal g, {required int days, DateTime? start}) {
    goal = g;
    custom = null;
    daysPerWeek = days;
    _edits.clear();
    startMonday = mondayOf(start ?? DateTime.now());
    _done.clear();
    _skipped.clear();
    _overrides.clear();
    _build();
    _autoComplete(notify: false);
    notifyListeners();
  }

  /// Tạo giáo án tự thiết kế.
  void createCustom(CustomPlan p, {DateTime? start}) {
    goal = null;
    custom = p;
    startMonday = mondayOf(start ?? DateTime.now());
    _done.clear();
    _skipped.clear();
    _overrides.clear();
    _edits.clear();
    _build();
    _autoComplete(notify: false);
    notifyListeners();
  }

  /// Sửa giáo án tự tạo đang dùng — giữ ngày bắt đầu và các buổi đã xong.
  void updateCustom(CustomPlan p) {
    custom = p;
    _build();
    _autoComplete(notify: false);
    notifyListeners();
  }

  void reset() {
    goal = null;
    custom = null;
    _edits.clear();
    startMonday = null;
    _done.clear();
    _skipped.clear();
    _overrides.clear();
    _workouts = [];
    notifyListeners();
  }

  void _build() {
    _workouts = [];
    if (!hasPlan) return;
    final c = custom;
    if (c != null) {
      final days = c.days.keys.toList()..sort();
      for (var w = 0; w < c.weeks; w++) {
        final f = c.factorOf(w);
        for (final d in days) {
          final slot = c.days[d]!;
          final v = slot.value * f;
          _add(
            id: 'w${w}_d$d',
            week: w,
            date: startMonday!.add(Duration(days: w * 7 + d - 1)),
            base: slot.copyWith(
              // km làm tròn 0,5 · phút làm tròn 5
              value: slot.byKm
                  ? math.max(0.5, (v * 2).round() / 2)
                  : math.max(5, (v / 5).round() * 5).toDouble(),
            ),
          );
        }
      }
      return;
    }

    final t = template;
    for (var w = 0; w < t.weeks.length; w++) {
      final base = t.weeks[w];
      // 4 buổi: chèn buổi thêm trước buổi dài cuối tuần
      final sessions = daysPerWeek == 4
          ? [base[0], base[1], t.extra(w), base[2]]
          : base;
      for (var i = 0; i < sessions.length; i++) {
        final s = sessions[i];
        _add(
          id: 'w${w}_$i',
          week: w,
          date: startMonday!.add(Duration(days: w * 7 + _weekdays[i] - 1)),
          base: PlanSlot(
            type: s.type,
            value: s.km ?? s.min!.toDouble(),
            byKm: s.km != null,
            note: s.desc,
          ),
        );
      }
    }
  }

  /// Thêm một buổi, áp dụng bài sửa tay và đổi bài theo điểm Sẵn sàng.
  void _add({
    required String id,
    required int week,
    required DateTime date,
    required PlanSlot base,
  }) {
    var slot = _edits[id] ?? base;
    if (_overrides[id] == 'easy') {
      slot = PlanSlot(
        type: WorkoutType.easy,
        value: 20,
        byKm: false,
        note: 'Đã đổi sang chạy nhẹ 20 phút vì điểm Sẵn sàng thấp. '
            'Bài gốc: ${slot.type.label} ${slot.targetText}.',
      );
    }
    _workouts.add(PlanWorkout(
      id: id,
      week: week,
      date: date,
      type: slot.type,
      minutes: slot.byKm ? null : slot.value.round(),
      meters: slot.byKm ? slot.value * 1000 : null,
      desc: slot.desc,
    ));
  }

  // ----------------------- Trạng thái -----------------------

  WorkoutStatus statusOf(PlanWorkout w) {
    if (_done.containsKey(w.id)) return WorkoutStatus.done;
    if (_overrides[w.id] == 'rest') return WorkoutStatus.rest;
    if (_skipped.contains(w.id)) return WorkoutStatus.skipped;
    final today = _day(DateTime.now());
    if (w.date == today) return WorkoutStatus.today;
    return w.date.isBefore(today) ? WorkoutStatus.missed : WorkoutStatus.upcoming;
  }

  /// Buổi chạy đã dùng để hoàn thành bài (null nếu đánh dấu tay).
  RunSession? runOf(PlanWorkout w) {
    final id = _done[w.id];
    if (id == null || id.isEmpty) return null;
    for (final r in RunHistory.instance.allOldestFirst) {
      if (r.id == id) return r;
    }
    return null;
  }

  int get doneCount => _workouts
      .where((w) =>
          _done.containsKey(w.id) || _overrides[w.id] == 'rest')
      .length;

  double get progress => _workouts.isEmpty ? 0 : doneCount / _workouts.length;

  /// Tuần hiện tại (0-based), giới hạn trong giáo án.
  int get currentWeek {
    if (!hasPlan) return 0;
    final diff = _day(DateTime.now()).difference(startMonday!).inDays;
    return (diff ~/ 7).clamp(0, totalWeeks - 1).toInt();
  }

  /// Đã qua buổi cuối hoặc đã làm hết mọi buổi.
  bool get finished {
    if (!hasPlan || _workouts.isEmpty) return false;
    return _day(DateTime.now()).isAfter(_workouts.last.date) ||
        doneCount == _workouts.length;
  }

  List<PlanWorkout> weekOf(int w) =>
      _workouts.where((x) => x.week == w).toList();

  PlanWorkout? get todayWorkout {
    final today = _day(DateTime.now());
    for (final w in _workouts) {
      if (w.date == today) return w;
    }
    return null;
  }

  /// Bài sắp tới chưa làm (kể cả hôm nay).
  PlanWorkout? get nextWorkout {
    final today = _day(DateTime.now());
    for (final w in _workouts) {
      if (!w.date.isBefore(today) &&
          !_done.containsKey(w.id) &&
          _overrides[w.id] != 'rest' &&
          !_skipped.contains(w.id)) {
        return w;
      }
    }
    return null;
  }

  // ----------------------- Điểm Sẵn sàng -----------------------

  /// Lời khuyên cho bài [w] dựa trên điểm Sẵn sàng hôm nay.
  ReadinessTip? tipFor(PlanWorkout w) {
    final r = HealthLog.instance.readiness();
    if (!r.hasData) return null;
    final s = r.score;
    if (s < 50) {
      return ReadinessTip(
        'Điểm Sẵn sàng $s — cơ thể chưa hồi phục. Nên nghỉ hoặc chỉ chạy rất nhẹ.',
        suggestRest: true,
        suggestEasy: w.type.hard,
      );
    }
    if (s < 65 && w.type.hard) {
      return ReadinessTip(
        'Điểm Sẵn sàng $s — hôm nay nên đổi ${w.type.label.toLowerCase()} '
        'thành chạy nhẹ Zone 2.',
        suggestEasy: true,
      );
    }
    if (s >= 80 && w.type.hard) {
      return ReadinessTip('Điểm Sẵn sàng $s — rất tốt, sẵn sàng cho bài nặng hôm nay! 💪');
    }
    return ReadinessTip('Điểm Sẵn sàng $s — ${r.label.toLowerCase()}, cứ tập theo kế hoạch.');
  }

  // ----------------------- Thao tác -----------------------

  void markDone(PlanWorkout w) {
    _done[w.id] = '';
    _skipped.remove(w.id);
    notifyListeners();
  }

  void skip(PlanWorkout w) {
    _skipped.add(w.id);
    _done.remove(w.id);
    notifyListeners();
  }

  /// Bỏ mọi đánh dấu, đổi bài của [w].
  void undo(PlanWorkout w) {
    _done.remove(w.id);
    _skipped.remove(w.id);
    _overrides.remove(w.id);
    _build();
    notifyListeners();
  }

  void switchToEasy(PlanWorkout w) {
    _overrides[w.id] = 'easy';
    _build();
    _autoComplete(notify: false);
    notifyListeners();
  }

  void switchToRest(PlanWorkout w) {
    _overrides[w.id] = 'rest';
    _done.remove(w.id);
    notifyListeners();
  }

  bool isSwitched(PlanWorkout w) => _overrides[w.id] == 'easy';

  bool isEdited(PlanWorkout w) => _edits.containsKey(w.id);

  /// Nội dung hiện tại của buổi [w] (để mở trình sửa).
  PlanSlot slotOf(PlanWorkout w) => PlanSlot(
        type: w.type,
        value: w.meters != null ? w.meters! / 1000 : w.minutes!.toDouble(),
        byKm: w.meters != null,
        note: _edits[w.id]?.note ?? w.desc,
      );

  /// Sửa riêng một buổi (áp dụng cho cả giáo án mẫu lẫn tự tạo).
  void editWorkout(PlanWorkout w, PlanSlot slot) {
    _edits[w.id] = slot;
    _overrides.remove(w.id);
    _build();
    _autoComplete(notify: false);
    notifyListeners();
  }

  /// Bỏ chỉnh sửa, trở về bài gốc của giáo án.
  void restoreWorkout(PlanWorkout w) {
    _edits.remove(w.id);
    _build();
    notifyListeners();
  }

  /// Buổi chạy mới → tìm bài phù hợp để đánh dấu hoàn thành:
  /// ưu tiên bài cùng ngày, sau đó bài bị lỡ trước đó trong cùng tuần.
  void _autoComplete({bool notify = true}) {
    if (!hasPlan) return;
    final used = _done.values.where((v) => v.isNotEmpty).toSet();
    var changed = false;
    for (final run in RunHistory.instance.allOldestFirst) {
      if (used.contains(run.id)) continue;
      final day = _day(run.startTime);
      if (day.isBefore(startMonday!)) continue;
      PlanWorkout? match;
      final open = _workouts.where((w) =>
          !_done.containsKey(w.id) &&
          !_skipped.contains(w.id) &&
          _overrides[w.id] != 'rest' &&
          w.satisfiedBy(run));
      for (final w in open) {
        if (w.date == day) {
          match = w;
          break;
        }
      }
      match ??= open
          .where((w) => mondayOf(w.date) == mondayOf(day) && w.date.isBefore(day))
          .firstOrNull;
      if (match != null) {
        _done[match.id] = run.id;
        used.add(run.id);
        changed = true;
      }
    }
    if (changed && notify) notifyListeners();
  }

  // ----------------------- Lưu trữ -----------------------

  Map<String, dynamic> toJson() => !hasPlan
      ? {}
      : {
          if (goal != null) 'goal': goal!.name,
          if (custom != null) 'custom': custom!.toJson(),
          'edits': {for (final e in _edits.entries) e.key: e.value.toJson()},
          'start': startMonday!.toIso8601String(),
          'days': daysPerWeek,
          'done': _done,
          'skipped': _skipped.toList(),
          'overrides': _overrides,
        };

  void loadJson(Map<String, dynamic> j) {
    _done.clear();
    _skipped.clear();
    _overrides.clear();
    _edits.clear();
    final g = j['goal'] as String?;
    final c = j['custom'] as Map<String, dynamic>?;
    final start = j['start'] as String?;
    if ((g == null && c == null) || start == null) {
      goal = null;
      custom = null;
      startMonday = null;
      _workouts = [];
      notifyListeners();
      return;
    }
    custom = c == null ? null : CustomPlan.fromJson(c);
    goal = g == null
        ? null
        : RunGoal.values.firstWhere((x) => x.name == g,
            orElse: () => RunGoal.run5k);
    startMonday = DateTime.parse(start);
    daysPerWeek = (j['days'] as num?)?.toInt() ?? 3;
    (j['done'] as Map<String, dynamic>? ?? {})
        .forEach((k, v) => _done[k] = v as String);
    _skipped.addAll((j['skipped'] as List? ?? []).cast<String>());
    (j['overrides'] as Map<String, dynamic>? ?? {})
        .forEach((k, v) => _overrides[k] = v as String);
    (j['edits'] as Map<String, dynamic>? ?? {}).forEach((k, v) =>
        _edits[k] = PlanSlot.fromJson(v as Map<String, dynamic>));
    _build();
    _autoComplete(notify: false);
    notifyListeners();
  }

  void clear() => reset();
}
