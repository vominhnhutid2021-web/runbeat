import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/run_models.dart';
import '../theme/app_colors.dart';

/// Bản đồ OpenStreetMap (đảo màu tối) dùng chung cho các màn chạy.
class RunMap extends StatelessWidget {
  const RunMap({
    super.key,
    this.controller,
    required this.center,
    this.zoom = 16,
    this.polylines = const [],
    this.marker,
    this.startMarker,
    this.ghostMarker,
    this.fitPoints,
    this.onMapReady,
    this.interactive = true,
  });

  final MapController? controller;
  final LatLng center;
  final double zoom;
  final List<Polyline> polylines;

  /// Chấm vị trí hiện tại (cam).
  final LatLng? marker;

  /// Chấm điểm xuất phát (xanh lá).
  final LatLng? startMarker;

  /// Vị trí "bóng ma" khi đua với chính mình.
  final LatLng? ghostMarker;

  /// Nếu có, bản đồ tự thu phóng để thấy hết các điểm này.
  final List<LatLng>? fitPoints;
  final VoidCallback? onMapReady;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final canFit = fitPoints != null && fitPoints!.length >= 2;

    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        initialCameraFit: canFit
            ? CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(fitPoints!),
                padding: const EdgeInsets.fromLTRB(40, 110, 40, 40),
              )
            : null,
        minZoom: 3,
        maxZoom: 20,
        backgroundColor: AppColors.background,
        onMapReady: onMapReady,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.runbeat.runbeat',
          // OSM chỉ có ảnh tới mức 19; phóng to hơn thì phóng ảnh mức 19 lên
          // (trước đây zoom quá 19 là bản đồ biến mất, chỉ còn lưới)
          maxNativeZoom: 19,
          maxZoom: 22,
          // Đảo màu bản đồ sáng thành tối cho hợp giao diện RunBeat
          tileBuilder: AppColors.isDark ? darkModeTileBuilder : null,
        ),
        PolylineLayer(polylines: polylines),
        MarkerLayer(
          markers: [
            if (startMarker != null)
              Marker(
                point: startMarker!,
                width: 18,
                height: 18,
                child: const _Dot(color: Color(0xFF22C55E), halo: false),
              ),
            if (ghostMarker != null)
              Marker(
                point: ghostMarker!,
                width: 34,
                height: 34,
                child: const _GhostDot(),
              ),
            if (marker != null)
              Marker(
                point: marker!,
                width: 44,
                height: 44,
                child: const _Dot(color: Color(0xFFFF7A1A), halo: true),
              ),
          ],
        ),
        Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.all(4),
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 9, color: AppColors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  /// Tạo đường lộ trình một màu, tách theo đoạn (mỗi lần tạm dừng là một đoạn).
  static List<Polyline> routeLines(
    List<TrackPoint> points, {
    Color? color,
    double width = 6,
  }) {
    color ??= AppColors.lime;
    final lines = <Polyline>[];
    var current = <LatLng>[];
    int? seg;
    for (final p in points) {
      if (seg != null && p.segment != seg) {
        if (current.length >= 2) {
          lines.add(Polyline(points: current, color: color, strokeWidth: width));
        }
        current = <LatLng>[];
      }
      seg = p.segment;
      current.add(p.position);
    }
    if (current.length >= 2) {
      lines.add(Polyline(points: current, color: color, strokeWidth: width));
    }
    return lines;
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.halo});
  final Color color;
  final bool halo;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
      ),
    );
    if (!halo) return dot;
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.25),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: dot,
    );
  }
}

/// Bóng ma: vòng tròn trắng mờ có biểu tượng 👻.
class _GhostDot extends StatelessWidget {
  const _GhostDot();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.75),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF8B5CF6), width: 2),
        ),
        alignment: Alignment.center,
        child: const Text('👻', style: TextStyle(fontSize: 17)),
      );
}
