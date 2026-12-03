import 'package:latlong2/latlong.dart';

import '../utils/geo.dart';
import 'run_models.dart';

/// Loại cung đường, dùng để lọc danh sách.
enum RouteType {
  park('Công viên'),
  river('Bờ sông'),
  street('Đường phố'),
  track('Sân chạy'),
  other('Khác');

  const RouteType(this.label);
  final String label;
}

/// Một cung đường đã lưu.
class SavedRoute {
  SavedRoute({
    required this.id,
    required this.name,
    required this.type,
    required this.points,
    this.elevations,
    required this.createdAt,
    DateTime? updatedAt,
    this.sample = false,
  })  : updatedAt = updatedAt ?? createdAt,
        distance = Geo.length(points);

  final String id;
  final String name;
  final RouteType type;
  final List<LatLng> points;

  /// Độ cao (mét) tại từng điểm — null nếu không có dữ liệu (vẽ tay, mẫu).
  final List<double>? elevations;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Cung đường mẫu có sẵn (tọa độ gần đúng).
  final bool sample;

  /// Chiều dài (mét)
  final double distance;

  /// Vòng khép kín: điểm cuối gần điểm đầu.
  bool get isLoop =>
      points.length > 2 && Geo.distance(points.first, points.last) < 40;

  double? get elevationGain =>
      elevations == null ? null : Geo.elevationGain(elevations!);

  /// Độ dốc trung bình (%) của phần leo lên.
  double? get avgGrade {
    final g = elevationGain;
    if (g == null || distance < 50) return null;
    return g / distance * 100;
  }

  SavedRoute copyWith({String? name, RouteType? type}) => SavedRoute(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        points: points,
        elevations: elevations,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        sample: sample,
      );

  /// Tạo cung đường từ một buổi chạy (rút gọn còn ~1 điểm mỗi 10 m).
  factory SavedRoute.fromRun(
    RunSession run, {
    required String name,
    required RouteType type,
  }) {
    final all = run.points.map((p) => p.position).toList();
    final keep = Geo.thinIndices(all, minGap: 10);
    final hasAlt = run.points.any((p) => p.altitude != null);
    return SavedRoute(
      id: 'r${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      type: type,
      points: [for (final i in keep) all[i]],
      elevations: hasAlt
          ? [for (final i in keep) run.points[i].altitude ?? 0]
          : null,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'points': [
          for (final p in points)
            [
              double.parse(p.latitude.toStringAsFixed(6)),
              double.parse(p.longitude.toStringAsFixed(6)),
            ]
        ],
        'elevations': elevations
            ?.map((e) => double.parse(e.toStringAsFixed(1)))
            .toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'sample': sample,
      };

  factory SavedRoute.fromJson(Map<String, dynamic> j) => SavedRoute(
        id: j['id'] as String,
        name: j['name'] as String,
        type: RouteType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => RouteType.other,
        ),
        points: (j['points'] as List)
            .map((p) => LatLng(
                  ((p as List)[0] as num).toDouble(),
                  (p[1] as num).toDouble(),
                ))
            .toList(),
        elevations: (j['elevations'] as List?)
            ?.map((e) => (e as num).toDouble())
            .toList(),
        createdAt: DateTime.parse(j['createdAt'] as String),
        updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
        sample: j['sample'] as bool? ?? false,
      );
}
