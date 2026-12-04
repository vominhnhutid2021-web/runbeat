import 'package:latlong2/latlong.dart';

import '../models/run_models.dart';
import '../models/saved_route.dart';
import '../utils/geo.dart';
import '../utils/formatters.dart';
import 'run_history.dart';

/// "Bóng ma" — một lần chạy trước trên cùng cung đường, được phát lại theo
/// thời gian để so với buổi chạy hiện tại.
///
/// So sánh theo quãng đường đã chạy tại cùng thời điểm:
///   khoảng cách = quãng đường bây giờ − quãng đường của bóng ma lúc đó
/// (dương = bạn đang dẫn trước).
class GhostRunner {
  GhostRunner(this.run, {required this.label}) {
    for (final p in run.points) {
      final t = p.elapsed.inMilliseconds / 1000;
      // bỏ điểm trùng thời gian để nội suy không bị chia cho 0
      if (_t.isNotEmpty && t <= _t.last) continue;
      _t.add(t);
      _d.add(p.distance);
      _pos.add(p.position);
    }
  }

  final RunSession run;

  /// "lần trước" hoặc "kỷ lục" — dùng trong câu nói.
  final String label;

  final List<double> _t = [];
  final List<double> _d = [];
  final List<LatLng> _pos = [];

  bool get usable => _t.length >= 2;

  /// Tổng quãng đường của lần chạy cũ.
  double get totalDistance => _d.isEmpty ? 0 : _d.last;

  double get totalSeconds => _t.isEmpty ? 0 : _t.last;

  /// Bóng ma đã về đích tại thời điểm [elapsed] chưa.
  bool finishedAt(Duration elapsed) =>
      elapsed.inMilliseconds / 1000 >= totalSeconds;

  /// Tìm chỉ số i sao cho list[i] <= x < list[i+1].
  static int _search(List<double> list, double x) {
    var lo = 0;
    var hi = list.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (list[mid] <= x) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// Quãng đường (mét) bóng ma đã chạy được sau [elapsed].
  double distanceAt(Duration elapsed) {
    if (!usable) return 0;
    final t = elapsed.inMilliseconds / 1000;
    if (t <= _t.first) return _d.first;
    if (t >= _t.last) return _d.last;
    final i = _search(_t, t);
    final f = (t - _t[i]) / (_t[i + 1] - _t[i]);
    return _d[i] + (_d[i + 1] - _d[i]) * f;
  }

  /// Vị trí của bóng ma sau [elapsed] (để vẽ trên bản đồ).
  LatLng? positionAt(Duration elapsed) {
    if (!usable) return null;
    final t = elapsed.inMilliseconds / 1000;
    if (t <= _t.first) return _pos.first;
    if (t >= _t.last) return _pos.last;
    final i = _search(_t, t);
    final f = (t - _t[i]) / (_t[i + 1] - _t[i]);
    final a = _pos[i];
    final b = _pos[i + 1];
    return LatLng(
      a.latitude + (b.latitude - a.latitude) * f,
      a.longitude + (b.longitude - a.longitude) * f,
    );
  }

  /// Bóng ma mất bao nhiêu giây để chạy được [meters] (null nếu chưa từng tới).
  double? timeAt(double meters) {
    if (!usable || meters > _d.last) return null;
    if (meters <= _d.first) return _t.first;
    // quãng đường tăng dần (có thể đứng yên lúc tạm dừng) → tìm nhị phân
    var lo = 0;
    var hi = _d.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (_d[mid] < meters) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final dd = _d[hi] - _d[lo];
    final f = dd <= 0 ? 0.0 : (meters - _d[lo]) / dd;
    return _t[lo] + (_t[hi] - _t[lo]) * f;
  }

  /// Khoảng cách dẫn trước (mét): dương = bạn nhanh hơn.
  double gapMeters(double distance, Duration elapsed) =>
      distance - distanceAt(elapsed);

  /// Chênh lệch thời gian (giây) tại cùng quãng đường: dương = bạn nhanh hơn.
  /// null nếu bạn đã chạy xa hơn cả lần trước.
  double? gapSeconds(double distance, Duration elapsed) {
    final t = timeAt(distance);
    if (t == null) return null;
    return t - elapsed.inMilliseconds / 1000;
  }

  /// "05/12 · 18:32 · pace 5:40"
  String get subtitle =>
      '${Fmt.date(run.startTime)} · ${Fmt.duration(run.duration)} · '
      'pace ${Fmt.pace(run.avgPace)}';

  // =================== Tìm các lần chạy trên một cung đường ===================

  /// Các buổi chạy đã đi trọn cung đường [route] (mới nhất trước).
  ///
  /// Buổi mới có lưu [RunSession.routeId]. Buổi cũ (trước khi có tính năng
  /// này, hoặc buổi đã dùng để tạo cung đường) được nhận ra bằng cách so hình
  /// dạng: ≥ 80% điểm của cung đường nằm trong 35 m quanh đường chạy.
  static List<RunSession> runsOn(SavedRoute route) {
    final result = <RunSession>[];
    for (final r in RunHistory.instance.runs) {
      if (r.points.length < 2) continue;
      if (r.routeId == route.id) {
        if (r.distance >= route.distance * 0.9) result.add(r);
        continue;
      }
      if (r.routeId != null) continue; // đã gắn với cung đường khác
      if (r.distance < route.distance * 0.9 ||
          r.distance > route.distance * 1.3) {
        continue;
      }
      if (_matches(route, r)) result.add(r);
    }
    return result;
  }

  static bool _matches(SavedRoute route, RunSession r) {
    // lấy mẫu ~30 điểm trên cung đường, ~1 điểm mỗi 15 m trên buổi chạy
    final runPts = [
      for (final i in Geo.thinIndices([for (final p in r.points) p.position],
          minGap: 15))
        r.points[i].position
    ];
    final step = (route.points.length / 30).ceil().clamp(1, 1000).toInt();
    var total = 0;
    var near = 0;
    for (var i = 0; i < route.points.length; i += step) {
      total++;
      final p = route.points[i];
      if (runPts.any((q) => Geo.distance(p, q) < 35)) near++;
    }
    // điểm xuất phát cũng phải gần nhau (cùng chiều chạy)
    final startOk = Geo.distance(route.points.first, r.points.first.position) < 80;
    return total > 0 && near / total >= 0.8 && startOk;
  }

  /// Thời gian (giây) để hoàn thành trọn cung đường của một buổi chạy.
  static double? routeTime(SavedRoute route, RunSession r) =>
      GhostRunner(r, label: '').timeAt(route.distance * 0.98);

  /// Lần chạy gần nhất trên cung đường.
  static GhostRunner? last(SavedRoute route, [List<RunSession>? onRoute]) {
    final runs = onRoute ?? runsOn(route);
    if (runs.isEmpty) return null;
    return GhostRunner(runs.first, label: 'lần trước');
  }

  /// Lần chạy nhanh nhất trên cung đường.
  static GhostRunner? best(SavedRoute route, [List<RunSession>? onRoute]) {
    RunSession? bestRun;
    double? bestTime;
    for (final r in onRoute ?? runsOn(route)) {
      final t = routeTime(route, r);
      if (t != null && (bestTime == null || t < bestTime)) {
        bestTime = t;
        bestRun = r;
      }
    }
    return bestRun == null ? null : GhostRunner(bestRun, label: 'kỷ lục');
  }
}
