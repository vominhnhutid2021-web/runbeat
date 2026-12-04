import '../models/run_models.dart';
import 'achievements.dart';
import 'run_history.dart';
import 'step_service.dart';

/// Kỳ tổng kết: một tháng hoặc cả năm.
class RecapPeriod {
  const RecapPeriod.month(this.year, this.month) : isYear = false;
  const RecapPeriod.year(this.year)
      : isYear = true,
        month = 1;

  final int year;
  final int month;
  final bool isYear;

  factory RecapPeriod.thisMonth() {
    final n = DateTime.now();
    return RecapPeriod.month(n.year, n.month);
  }

  factory RecapPeriod.thisYear() => RecapPeriod.year(DateTime.now().year);

  DateTime get start => DateTime(year, isYear ? 1 : month);

  /// Ngày đầu của kỳ kế tiếp (không tính vào kỳ này).
  DateTime get end => isYear ? DateTime(year + 1) : DateTime(year, month + 1);

  RecapPeriod get previous => isYear
      ? RecapPeriod.year(year - 1)
      : RecapPeriod.month(month == 1 ? year - 1 : year, month == 1 ? 12 : month - 1);

  RecapPeriod get next => isYear
      ? RecapPeriod.year(year + 1)
      : RecapPeriod.month(month == 12 ? year + 1 : year, month == 12 ? 1 : month + 1);

  bool get isFuture => start.isAfter(DateTime.now());

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  /// "Tháng 12/2026" hoặc "Năm 2026"
  String get label => isYear ? 'Năm $year' : 'Tháng $month/$year';

  /// "tháng này" / "năm nay" (dùng trong câu)
  String get unitWord => isYear ? 'năm' : 'tháng';
}

/// Toàn bộ số liệu tổng kết của một kỳ — tính lại từ lịch sử chạy,
/// bước chân và huy chương nên luôn khớp dữ liệu.
class Recap {
  Recap._(this.period);

  final RecapPeriod period;

  List<RunSession> runs = [];
  double totalMeters = 0;
  Duration totalTime = Duration.zero;
  int totalCalories = 0;

  /// Số ngày có chạy.
  int activeDays = 0;

  /// Chuỗi ngày chạy liên tiếp dài nhất trong kỳ.
  int longestStreak = 0;

  RunSession? longestRun;

  /// Buổi có pace trung bình tốt nhất (chỉ xét buổi ≥ 1 km).
  RunSession? fastestRun;

  /// Km nhanh nhất (giây) trong mọi buổi chạy.
  int? bestKmSeconds;

  /// Giờ hay bắt đầu chạy nhất (0..23).
  int? favoriteHour;

  /// Thứ hay chạy nhất (1 = Thứ Hai .. 7 = Chủ nhật).
  int? favoriteWeekday;

  /// Số buổi theo buổi trong ngày: sáng / trưa / chiều / tối.
  Map<String, int> timeOfDay = {'Sáng': 0, 'Trưa': 0, 'Chiều': 0, 'Tối': 0};

  /// Km theo từng ngày (kỳ tháng) hoặc từng tháng (kỳ năm), đơn vị mét.
  List<double> buckets = [];

  int totalSteps = 0;
  int bestStepDay = 0;
  DateTime? bestStepDate;

  List<EarnedMedal> medals = [];

  /// Quãng đường kỳ trước (để so sánh).
  double previousMeters = 0;

  bool get isEmpty => runs.isEmpty;

  double? get avgPace =>
      totalMeters < 50 ? null : totalTime.inSeconds / (totalMeters / 1000);

  /// % thay đổi so với kỳ trước (null nếu kỳ trước không chạy).
  double? get changeVsPrevious => previousMeters <= 0
      ? null
      : (totalMeters - previousMeters) / previousMeters * 100;

  /// Danh hiệu vui dựa trên thói quen chạy.
  ({String title, String desc}) get persona {
    if (runs.isEmpty) {
      return (title: 'Đang khởi động', desc: 'Chưa có buổi chạy nào — xỏ giày thôi!');
    }
    final morning = timeOfDay['Sáng']!;
    final night = timeOfDay['Tối']!;
    final pace = fastestRun?.avgPace;
    if (longestStreak >= 7) {
      return (title: 'Chiến binh bền bỉ', desc: 'Chạy $longestStreak ngày liên tiếp không nghỉ.');
    }
    if (pace != null && pace < 330) {
      return (title: 'Tay đua tốc độ', desc: 'Pace tốt nhất chỉ ${_pace(pace)} /km.');
    }
    if (longestRun != null && longestRun!.distance >= 10000) {
      return (title: 'Kẻ chinh phục đường dài', desc: 'Từng chạy một mạch hơn 10 km.');
    }
    if (morning * 2 > runs.length) {
      return (title: 'Chim sớm', desc: 'Phần lớn buổi chạy diễn ra vào buổi sáng.');
    }
    if (night * 2 > runs.length) {
      return (title: 'Cú đêm', desc: 'Thích chạy khi thành phố đã lên đèn.');
    }
    if (activeDays >= (period.isYear ? 100 : 12)) {
      return (title: 'Người chạy chăm chỉ', desc: 'Có mặt trên đường chạy $activeDays ngày.');
    }
    return (title: 'Người chạy mới nổi', desc: 'Mỗi buổi chạy là một bước tiến.');
  }

  /// So sánh quãng đường cho vui.
  String get funFact {
    final km = totalMeters / 1000;
    if (km <= 0) return 'Hãy bắt đầu buổi chạy đầu tiên của ${period.unitWord} này!';
    // Hồ Gươm một vòng khoảng 1,7 km; Sài Gòn – Hà Nội khoảng 1.700 km
    if (km < 20) {
      final laps = (km / 1.7).toStringAsFixed(1).replaceAll('.', ',');
      return 'Bằng chạy $laps vòng quanh Hồ Gươm.';
    }
    if (km < 300) {
      final pct = (km / 1700 * 100).toStringAsFixed(1).replaceAll('.', ',');
      return 'Đã đi được $pct% quãng đường Sài Gòn – Hà Nội.';
    }
    final times = (km / 1700).toStringAsFixed(2).replaceAll('.', ',');
    return 'Bằng $times lần chạy từ Sài Gòn ra Hà Nội!';
  }

  static String _pace(double s) {
    final t = s.round();
    return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Tính tổng kết cho một kỳ.
  static Recap compute(RecapPeriod p) {
    final r = Recap._(p);
    final all = RunHistory.instance.allOldestFirst;
    r.runs = all.where((x) => p.contains(x.startTime)).toList();

    r.previousMeters = all
        .where((x) => p.previous.contains(x.startTime))
        .fold(0.0, (s, x) => s + x.distance);

    final hourCount = List<int>.filled(24, 0);
    final dayCount = List<int>.filled(8, 0);
    final days = <String>{};

    r.buckets = List<double>.filled(
        p.isYear ? 12 : DateTime(p.year, p.month + 1, 0).day, 0);

    for (final x in r.runs) {
      r.totalMeters += x.distance;
      r.totalTime += x.duration;
      r.totalCalories += x.calories;
      days.add(_dayKey(x.startTime));
      hourCount[x.startTime.hour]++;
      dayCount[x.startTime.weekday]++;

      final h = x.startTime.hour;
      final tod = h < 11 ? 'Sáng' : h < 14 ? 'Trưa' : h < 18 ? 'Chiều' : 'Tối';
      r.timeOfDay[tod] = r.timeOfDay[tod]! + 1;

      final bi = p.isYear ? x.startTime.month - 1 : x.startTime.day - 1;
      r.buckets[bi] += x.distance;

      if (r.longestRun == null || x.distance > r.longestRun!.distance) {
        r.longestRun = x;
      }
      final pace = x.avgPace;
      if (x.distance >= 1000 && pace != null) {
        final best = r.fastestRun?.avgPace;
        if (best == null || pace < best) r.fastestRun = x;
      }
      for (final s in x.splits) {
        final sec = s.inSeconds;
        if (sec > 0 && (r.bestKmSeconds == null || sec < r.bestKmSeconds!)) {
          r.bestKmSeconds = sec;
        }
      }
    }
    r.activeDays = days.length;

    if (r.runs.isNotEmpty) {
      r.favoriteHour = _argMax(hourCount);
      r.favoriteWeekday = _argMax(dayCount);
    }

    // Chuỗi ngày liên tiếp dài nhất trong kỳ
    var run = 0;
    for (var d = p.start; d.isBefore(p.end); d = DateTime(d.year, d.month, d.day + 1)) {
      if (days.contains(_dayKey(d))) {
        run++;
        if (run > r.longestStreak) r.longestStreak = run;
      } else {
        run = 0;
      }
    }

    // Bước chân (chỉ tới hôm nay)
    final today = DateTime.now();
    for (var d = p.start;
        d.isBefore(p.end) && !d.isAfter(today);
        d = DateTime(d.year, d.month, d.day + 1)) {
      final s = StepService.instance.stepsOn(d);
      r.totalSteps += s;
      if (s > r.bestStepDay) {
        r.bestStepDay = s;
        r.bestStepDate = d;
      }
    }

    r.medals = ChallengeService.instance.allMedals
        .where((m) => m.date != null && p.contains(m.date!))
        .toList();
    return r;
  }

  static int _argMax(List<int> v) {
    var best = 0;
    for (var i = 1; i < v.length; i++) {
      if (v[i] > v[best]) best = i;
    }
    return best;
  }
}
