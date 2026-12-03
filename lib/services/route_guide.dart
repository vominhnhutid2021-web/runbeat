import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/saved_route.dart';
import '../utils/geo.dart';

enum TurnDirection { slightLeft, left, sharpLeft, slightRight, right, sharpRight, uTurn }

extension TurnText on TurnDirection {
  String get text => switch (this) {
        TurnDirection.slightLeft => 'Rẽ nhẹ sang trái',
        TurnDirection.left => 'Rẽ trái',
        TurnDirection.sharpLeft => 'Rẽ gắt sang trái',
        TurnDirection.slightRight => 'Rẽ nhẹ sang phải',
        TurnDirection.right => 'Rẽ phải',
        TurnDirection.sharpRight => 'Rẽ gắt sang phải',
        TurnDirection.uTurn => 'Quay đầu',
      };

  bool get isLeft =>
      this == TurnDirection.slightLeft ||
      this == TurnDirection.left ||
      this == TurnDirection.sharpLeft;
}

/// Một chỗ rẽ trên cung đường.
class RouteTurn {
  const RouteTurn({required this.at, required this.direction});

  /// Vị trí chỗ rẽ, tính bằng mét từ điểm xuất phát.
  final double at;
  final TurnDirection direction;
}

/// Kết quả dẫn đường tại một thời điểm.
class GuideState {
  const GuideState({
    required this.progress,
    required this.total,
    required this.offRoute,
    required this.distanceToRoute,
    this.nextTurn,
    this.distanceToTurn,
    required this.finished,
  });

  /// Đã đi được bao nhiêu mét dọc theo cung đường.
  final double progress;
  final double total;
  final bool offRoute;

  /// Khoảng cách từ vị trí hiện tại tới cung đường (mét).
  final double distanceToRoute;
  final RouteTurn? nextTurn;
  final double? distanceToTurn;
  final bool finished;

  double get remaining => math.max(0, total - progress);
  double get fraction =>
      total == 0 ? 0 : (progress / total).clamp(0.0, 1.0).toDouble();
}

/// Dẫn đường theo một cung đường đã lưu: biết mình đang ở đâu trên cung đường,
/// có lệch đường không, và chỗ rẽ tiếp theo.
class RouteGuide {
  RouteGuide(this.route)
      : path = route.points,
        cum = Geo.cumulative(route.points) {
    turns = _detectTurns();
  }

  final SavedRoute route;
  final List<LatLng> path;
  final List<double> cum;
  late final List<RouteTurn> turns;

  /// Cách cung đường hơn 40 m thì coi là đi lệch.
  static const offRouteMeters = 40.0;

  double _progress = 0;

  double get total => cum.isEmpty ? 0 : cum.last;

  /// Cập nhật với vị trí mới.
  GuideState update(LatLng pos) {
    // Ưu tiên tìm quanh vị trí cũ (−50 m … +300 m) để không "nhảy" sang
    // đoạn khác khi cung đường đi qua lại cùng một chỗ (vòng, đường đi-về).
    var best = _nearest(pos, _progress - 50, _progress + 300);
    if (best.$1 > offRouteMeters) {
      final global = _nearest(pos, 0, total);
      // chỉ nhảy sang chỗ khác nếu gần hơn hẳn
      if (global.$1 + 15 < best.$1) best = global;
    }
    final (dist, along) = best;
    final offRoute = dist > offRouteMeters;
    // Tiến độ chỉ tăng (tránh nhảy lùi vì nhiễu GPS)
    if (!offRoute && along > _progress) _progress = along;

    RouteTurn? next;
    for (final t in turns) {
      if (t.at > _progress + 5) {
        next = t;
        break;
      }
    }

    return GuideState(
      progress: _progress,
      total: total,
      offRoute: offRoute,
      distanceToRoute: dist,
      nextTurn: next,
      distanceToTurn: next == null ? null : next.at - _progress,
      finished: total > 0 && _progress >= total - 25,
    );
  }

  /// Tìm điểm gần nhất trên cung đường trong khoảng [from, to] mét.
  /// Trả về (khoảng cách tới cung đường, vị trí dọc cung đường).
  (double, double) _nearest(LatLng p, double from, double to) {
    var bestDist = double.infinity;
    var bestAlong = 0.0;
    for (var i = 1; i < path.length; i++) {
      if (cum[i] < from || cum[i - 1] > to) continue;
      final (d, t) = Geo.projectOnSegment(p, path[i - 1], path[i]);
      if (d < bestDist) {
        bestDist = d;
        bestAlong = cum[i - 1] + t * (cum[i] - cum[i - 1]);
      }
    }
    return (bestDist, bestAlong);
  }

  /// Tìm các chỗ rẽ: so hướng đi 20 m trước và 20 m sau mỗi điểm,
  /// góc lệch từ 35° trở lên là một chỗ rẽ.
  List<RouteTurn> _detectTurns() {
    if (path.length < 3) return const [];
    final candidates = <(double, double)>[]; // (vị trí, góc)
    for (var i = 1; i < path.length - 1; i++) {
      final at = cum[i];
      if (at < 15 || at > total - 15) continue;
      final before = Geo.pointAt(path, cum, at - 20);
      final after = Geo.pointAt(path, cum, at + 20);
      final angle = Geo.turnAngle(
        Geo.bearing(before, path[i]),
        Geo.bearing(path[i], after),
      );
      if (angle.abs() >= 35) candidates.add((at, angle));
    }

    // Các điểm rẽ sát nhau (< 30 m) gộp thành một, giữ góc lớn nhất
    final merged = <(double, double)>[];
    for (final c in candidates) {
      if (merged.isNotEmpty && c.$1 - merged.last.$1 < 30) {
        if (c.$2.abs() > merged.last.$2.abs()) merged[merged.length - 1] = c;
      } else {
        merged.add(c);
      }
    }

    return [
      for (final (at, angle) in merged)
        RouteTurn(at: at, direction: _directionOf(angle)),
    ];
  }

  static TurnDirection _directionOf(double angle) {
    final a = angle.abs();
    final right = angle > 0;
    if (a >= 150) return TurnDirection.uTurn;
    if (a >= 110) return right ? TurnDirection.sharpRight : TurnDirection.sharpLeft;
    if (a >= 60) return right ? TurnDirection.right : TurnDirection.left;
    return right ? TurnDirection.slightRight : TurnDirection.slightLeft;
  }
}
