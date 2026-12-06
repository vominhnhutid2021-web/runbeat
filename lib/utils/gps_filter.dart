import 'package:latlong2/latlong.dart';

/// Bộ lọc Kalman đơn giản cho vị trí GPS.
///
/// Mỗi điểm mới được "kéo" về phía vị trí cũ tùy theo độ tin cậy:
///   - GPS sai số lớn (accuracy cao) → tin ít, di chuyển ít
///   - lâu rồi chưa có điểm → tin nhiều hơn (người đã đi xa)
/// Nhờ vậy đường chạy mượt hơn và các cú "nhảy" GPS bị dập bớt,
/// quãng đường không bị cộng dư khi đi chậm.
class GpsKalman {
  GpsKalman({this.metersPerSecond = 3});

  /// Tốc độ di chuyển dự kiến (m/s) — độ "linh hoạt" của bộ lọc.
  final double metersPerSecond;

  double _lat = 0;
  double _lng = 0;
  double _variance = -1; // < 0 = chưa có điểm nào
  int _tsMs = 0;

  void reset() => _variance = -1;

  LatLng process(double lat, double lng, double accuracy, int tsMs) {
    final acc = accuracy < 1 ? 1.0 : accuracy;
    if (_variance < 0) {
      _lat = lat;
      _lng = lng;
      _tsMs = tsMs;
      _variance = acc * acc;
      return LatLng(lat, lng);
    }
    final dt = tsMs - _tsMs;
    if (dt > 0) {
      _variance += dt * metersPerSecond * metersPerSecond / 1000;
      _tsMs = tsMs;
    }
    final k = _variance / (_variance + acc * acc);
    _lat += k * (lat - _lat);
    _lng += k * (lng - _lng);
    _variance = (1 - k) * _variance;
    return LatLng(_lat, _lng);
  }
}
