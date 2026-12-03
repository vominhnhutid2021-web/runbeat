import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Các phép tính bản đồ dùng chung (khoảng cách, hướng, chiếu điểm lên đường).
class Geo {
  Geo._();

  static const _earthRadius = 6371000.0; // mét

  /// Khoảng cách giữa 2 điểm (mét) — công thức haversine.
  static double distance(LatLng a, LatLng b) {
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.latitude)) *
            math.cos(_rad(b.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadius * math.asin(math.min(1.0, math.sqrt(h)));
  }

  /// Hướng đi từ a tới b, tính bằng độ (0 = Bắc, 90 = Đông).
  static double bearing(LatLng a, LatLng b) {
    final lat1 = _rad(a.latitude);
    final lat2 = _rad(b.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    return (_deg(math.atan2(y, x)) + 360) % 360;
  }

  /// Góc rẽ từ hướng [from] sang hướng [to], trong khoảng -180..180.
  /// Dương = rẽ phải, âm = rẽ trái.
  static double turnAngle(double from, double to) {
    var d = (to - from) % 360;
    if (d > 180) d -= 360;
    if (d < -180) d += 360;
    return d;
  }

  /// Quãng đường cộng dồn tại mỗi điểm của đường đi.
  static List<double> cumulative(List<LatLng> path) {
    final cum = List<double>.filled(path.length, 0);
    for (var i = 1; i < path.length; i++) {
      cum[i] = cum[i - 1] + distance(path[i - 1], path[i]);
    }
    return cum;
  }

  static double length(List<LatLng> path) =>
      path.length < 2 ? 0 : cumulative(path).last;

  /// Điểm nằm trên đường đi, cách điểm đầu [d] mét.
  static LatLng pointAt(List<LatLng> path, List<double> cum, double d) {
    if (path.isEmpty) return const LatLng(0, 0);
    if (d <= 0) return path.first;
    if (d >= cum.last) return path.last;
    var i = 1;
    while (i < cum.length && cum[i] < d) {
      i++;
    }
    final segLen = cum[i] - cum[i - 1];
    final t = segLen == 0 ? 0.0 : (d - cum[i - 1]) / segLen;
    final a = path[i - 1];
    final b = path[i];
    return LatLng(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
  }

  /// Chiếu điểm [p] lên đoạn thẳng a–b. Trả về (khoảng cách tới đoạn, tỉ lệ t 0..1).
  /// Dùng phép chiếu phẳng cục bộ — đủ chính xác cho đoạn ngắn vài trăm mét.
  static (double, double) projectOnSegment(LatLng p, LatLng a, LatLng b) {
    final cosLat = math.cos(_rad(p.latitude));
    double x(LatLng q) => _rad(q.longitude) * _earthRadius * cosLat;
    double y(LatLng q) => _rad(q.latitude) * _earthRadius;

    final ax = x(a), ay = y(a), bx = x(b), by = y(b), px = x(p), py = y(p);
    final dx = bx - ax, dy = by - ay;
    final len2 = dx * dx + dy * dy;
    var t = len2 == 0 ? 0.0 : ((px - ax) * dx + (py - ay) * dy) / len2;
    t = t.clamp(0.0, 1.0).toDouble();
    final cx = ax + t * dx, cy = ay + t * dy;
    final dist = math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
    return (dist, t);
  }

  /// Rút gọn đường đi: chỉ giữ điểm cách điểm giữ trước ít nhất [minGap] mét.
  /// Trả về chỉ số các điểm được giữ (luôn giữ điểm cuối).
  static List<int> thinIndices(List<LatLng> path, {double minGap = 10}) {
    if (path.length <= 2) return List.generate(path.length, (i) => i);
    final keep = <int>[0];
    for (var i = 1; i < path.length - 1; i++) {
      if (distance(path[keep.last], path[i]) >= minGap) keep.add(i);
    }
    keep.add(path.length - 1);
    return keep;
  }

  /// Tổng độ cao leo lên (mét), bỏ qua dao động nhỏ hơn [threshold].
  static double elevationGain(List<double> elevations, {double threshold = 2}) {
    if (elevations.length < 2) return 0;
    var gain = 0.0;
    var ref = elevations.first;
    for (final e in elevations.skip(1)) {
      if (e - ref >= threshold) {
        gain += e - ref;
        ref = e;
      } else if (ref - e >= threshold) {
        ref = e;
      }
    }
    return gain;
  }

  static double _rad(double deg) => deg * math.pi / 180;
  static double _deg(double rad) => rad * 180 / math.pi;
}
