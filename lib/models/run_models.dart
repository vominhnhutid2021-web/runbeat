import 'package:latlong2/latlong.dart';

import '../services/interval_workout.dart' show IntervalResult;

/// Một điểm GPS đã ghi trong buổi chạy.
class TrackPoint {
  const TrackPoint({
    required this.position,
    required this.elapsed,
    required this.distance,
    required this.segment,
    required this.speed,
    this.altitude,
  });

  final LatLng position;

  /// Độ cao (mét so với mực nước biển) nếu GPS có cung cấp.
  final double? altitude;

  /// Thời gian chạy (không tính lúc tạm dừng) tại điểm này.
  final Duration elapsed;

  /// Quãng đường cộng dồn (mét) tại điểm này.
  final double distance;

  /// Đoạn thứ mấy — mỗi lần tạm dừng rồi chạy tiếp sẽ sang đoạn mới,
  /// để không vẽ đường thẳng nối hai chỗ cách xa nhau.
  final int segment;

  /// Tốc độ tức thời (m/s) so với điểm trước.
  final double speed;

  /// Lưu gọn dạng mảng để tiết kiệm dung lượng:
  /// [vĩ độ, kinh độ, ms, mét, đoạn, tốc độ, (độ cao)]
  List<num> toJson() => [
        double.parse(position.latitude.toStringAsFixed(6)),
        double.parse(position.longitude.toStringAsFixed(6)),
        elapsed.inMilliseconds,
        double.parse(distance.toStringAsFixed(1)),
        segment,
        double.parse(speed.toStringAsFixed(2)),
        if (altitude != null) double.parse(altitude!.toStringAsFixed(1)),
      ];

  factory TrackPoint.fromJson(List<dynamic> j) => TrackPoint(
        position: LatLng((j[0] as num).toDouble(), (j[1] as num).toDouble()),
        elapsed: Duration(milliseconds: (j[2] as num).toInt()),
        distance: (j[3] as num).toDouble(),
        segment: (j[4] as num).toInt(),
        speed: (j[5] as num).toDouble(),
        // dữ liệu cũ (trước khi có độ cao) chỉ có 6 phần tử
        altitude: j.length > 6 ? (j[6] as num).toDouble() : null,
      );
}

/// Một buổi chạy đã hoàn thành.
class RunSession {
  RunSession({
    required this.id,
    required this.startTime,
    required this.duration,
    required this.distance,
    required this.points,
    required this.splits,
    required this.calories,
    required this.simulated,
    this.heartRates = const [],
    this.hrSimulated = true,
    this.avgCadence,
    this.routeId,
    this.ghostDeltaSec,
    this.ghostLabel,
    this.intervals,
    this.intervalName,
  });

  final String id;
  final DateTime startTime;
  final Duration duration;

  /// Tổng quãng đường (mét)
  final double distance;
  final List<TrackPoint> points;

  /// Thời gian của từng km trọn vẹn.
  final List<Duration> splits;
  final int calories;

  /// true nếu ghi bằng chế độ demo (GPS giả lập).
  final bool simulated;

  /// Nhịp tim lấy mẫu mỗi [hrInterval] giây.
  final List<int> heartRates;
  static const hrInterval = 5;

  /// Nhịp tim là giả lập (chưa có dây đeo ngực).
  final bool hrSimulated;

  /// Số bước mỗi phút trung bình (null nếu không đo được).
  final int? avgCadence;

  /// Cung đường đã chạy theo (null nếu chạy tự do).
  final String? routeId;

  /// Kết quả đua với chính mình: dương = nhanh hơn bóng ma bao nhiêu giây.
  /// (gán lúc kết thúc buổi chạy, trước khi lưu)
  int? ghostDeltaSec;

  /// "lần trước" / "kỷ lục"
  String? ghostLabel;

  /// Kết quả từng đoạn nếu là buổi chạy biến tốc (gán lúc kết thúc).
  List<IntervalResult>? intervals;

  /// Tên bài biến tốc, ví dụ "6 × 400 m".
  String? intervalName;

  int? get avgHr => heartRates.isEmpty
      ? null
      : (heartRates.reduce((a, b) => a + b) / heartRates.length).round();

  int? get maxHr =>
      heartRates.isEmpty ? null : heartRates.reduce((a, b) => a > b ? a : b);

  /// Độ dài sải chân trung bình (mét) = quãng đường / tổng số bước.
  double? get avgStride {
    final c = avgCadence;
    if (c == null || c == 0 || duration.inSeconds == 0) return null;
    final steps = c * duration.inSeconds / 60;
    return distance / steps;
  }

  String get name => _runName(startTime);

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': startTime.toIso8601String(),
        'durationMs': duration.inMilliseconds,
        'distance': distance,
        'points': points.map((p) => p.toJson()).toList(),
        'splitsMs': splits.map((d) => d.inMilliseconds).toList(),
        'calories': calories,
        'simulated': simulated,
        'hr': heartRates,
        'hrSimulated': hrSimulated,
        'cadence': avgCadence,
        if (routeId != null) 'routeId': routeId,
        if (ghostDeltaSec != null) 'ghostDelta': ghostDeltaSec,
        if (ghostLabel != null) 'ghostLabel': ghostLabel,
        if (intervals != null && intervals!.isNotEmpty)
          'intervals': [for (final r in intervals!) r.toJson()],
        if (intervalName != null) 'intervalName': intervalName,
      };

  factory RunSession.fromJson(Map<String, dynamic> j) => RunSession(
        id: j['id'] as String,
        startTime: DateTime.parse(j['start'] as String),
        duration: Duration(milliseconds: (j['durationMs'] as num).toInt()),
        distance: (j['distance'] as num).toDouble(),
        points: (j['points'] as List)
            .map((p) => TrackPoint.fromJson(p as List<dynamic>))
            .toList(),
        splits: (j['splitsMs'] as List)
            .map((ms) => Duration(milliseconds: (ms as num).toInt()))
            .toList(),
        calories: (j['calories'] as num).toInt(),
        simulated: j['simulated'] as bool? ?? false,
        heartRates: (j['hr'] as List? ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        hrSimulated: j['hrSimulated'] as bool? ?? true,
        avgCadence: (j['cadence'] as num?)?.toInt(),
        routeId: j['routeId'] as String?,
        ghostDeltaSec: (j['ghostDelta'] as num?)?.toInt(),
        ghostLabel: j['ghostLabel'] as String?,
        intervals: (j['intervals'] as List?)
            ?.map((e) => IntervalResult.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        intervalName: j['intervalName'] as String?,
      );

  /// Pace trung bình (giây/km)
  double? get avgPace =>
      distance < 50 ? null : duration.inSeconds / (distance / 1000);

  /// Pace từng km, gồm cả km cuối chưa trọn (nếu dài hơn 100 m).
  List<KmPace> get kmPaces {
    final result = <KmPace>[];
    for (var i = 0; i < splits.length; i++) {
      result.add(KmPace(
        label: 'Km ${i + 1}',
        secPerKm: splits[i].inSeconds.toDouble(),
      ));
    }
    final rest = distance - splits.length * 1000;
    if (rest > 100) {
      final usedTime =
          splits.fold<int>(0, (sum, d) => sum + d.inSeconds);
      final restTime = duration.inSeconds - usedTime;
      result.add(KmPace(
        label: 'Km ${splits.length + 1}',
        secPerKm: restTime / (rest / 1000),
        partialKm: rest / 1000,
      ));
    }
    return result;
  }

  static String _runName(DateTime d) {
    final h = d.hour;
    if (h < 11) return 'Chạy sáng';
    if (h < 14) return 'Chạy trưa';
    if (h < 18) return 'Chạy chiều';
    return 'Chạy tối';
  }
}

class KmPace {
  const KmPace({required this.label, required this.secPerKm, this.partialKm});
  final String label;
  final double secPerKm;

  /// Khác null nếu là km cuối chưa trọn (ví dụ 0,2 km).
  final double? partialKm;
}
