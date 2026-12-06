import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../models/saved_route.dart';
import '../../services/permission_service.dart';
import '../../services/route_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/geo.dart';
import 'route_widgets.dart';

/// Vẽ cung đường bằng cách chạm lên bản đồ.
class RouteEditorScreen extends StatefulWidget {
  const RouteEditorScreen({super.key});

  @override
  State<RouteEditorScreen> createState() => _RouteEditorScreenState();
}

class _RouteEditorScreenState extends State<RouteEditorScreen> {
  static const _defaultCenter = LatLng(10.7769, 106.7009); // Q.1, TP.HCM

  final _mapController = MapController();
  bool _mapReady = false;
  final List<LatLng> _points = [];
  bool _closeLoop = false;

  List<LatLng> get _path =>
      _closeLoop && _points.length > 2 ? [..._points, _points.first] : _points;

  @override
  void initState() {
    super.initState();
    _goToMyLocation();
  }

  Future<void> _goToMyLocation() async {
    if (!await PermissionService.isLocationGranted()) return;
    try {
      final p = await Geolocator.getLastKnownPosition();
      if (p != null && _mapReady && mounted) {
        _mapController.move(LatLng(p.latitude, p.longitude), 16);
      }
    } catch (_) {}
  }

  void _onTap(TapPosition _, LatLng p) => setState(() => _points.add(p));

  Future<void> _save() async {
    final result = await showSaveRouteSheet(context);
    if (result == null || !mounted) return;
    final route = SavedRoute(
      id: 'r${DateTime.now().millisecondsSinceEpoch}',
      name: result.$1,
      type: result.$2,
      points: List.of(_path),
      createdAt: DateTime.now(),
    );
    RouteStore.instance.add(route);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(content: Text('Đã lưu cung đường "${route.name}"')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final length = Geo.length(_path);
    final canSave = _points.length >= 2 && length >= 100;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMapTapWrapper(
              controller: _mapController,
              center: _defaultCenter,
              path: _path,
              points: _points,
              onTap: _onTap,
              onReady: () {
                _mapReady = true;
                _goToMyLocation();
              },
            ),
          ),

          // Thanh trên
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _RoundIcon(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        _points.isEmpty
                            ? 'Chạm lên bản đồ để thêm điểm'
                            : '${_points.length} điểm · ${Fmt.km(length)} km',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bảng điều khiển dưới
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        _ToolButton(
                          icon: Icons.undo_rounded,
                          label: 'Hoàn tác',
                          onTap: _points.isEmpty
                              ? null
                              : () => setState(() => _points.removeLast()),
                        ),
                        _ToolButton(
                          icon: Icons.delete_outline_rounded,
                          label: 'Xóa hết',
                          onTap: _points.isEmpty
                              ? null
                              : () => setState(_points.clear),
                        ),
                        _ToolButton(
                          icon: Icons.loop_rounded,
                          label: 'Khép vòng',
                          active: _closeLoop,
                          onTap: () => setState(() => _closeLoop = !_closeLoop),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.textOnLime,
                          disabledBackgroundColor:
                              AppColors.lime.withValues(alpha: 0.3),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        onPressed: canSave ? _save : null,
                        child: Text(canSave
                            ? 'Lưu cung đường'
                            : 'Cần ít nhất 2 điểm, dài trên 100 m'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bản đồ có xử lý chạm để thêm điểm.
class FlutterMapTapWrapper extends StatelessWidget {
  const FlutterMapTapWrapper({
    super.key,
    required this.controller,
    required this.center,
    required this.path,
    required this.points,
    required this.onTap,
    required this.onReady,
  });

  final MapController controller;
  final LatLng center;
  final List<LatLng> path;
  final List<LatLng> points;
  final TapCallback onTap;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 15.5,
        minZoom: 3,
        maxZoom: 20,
        backgroundColor: AppColors.background,
        onTap: onTap,
        onMapReady: onReady,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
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
          tileBuilder: AppColors.isDark ? darkModeTileBuilder : null,
        ),
        if (path.length >= 2)
          PolylineLayer(polylines: [
            Polyline(points: path, color: AppColors.lime, strokeWidth: 5),
          ]),
        MarkerLayer(
          markers: [
            for (var i = 0; i < points.length; i++)
              Marker(
                point: points[i],
                width: i == 0 ? 20 : 12,
                height: i == 0 ? 20 : 12,
                child: Container(
                  decoration: BoxDecoration(
                    color: i == 0 ? const Color(0xFF22C55E) : AppColors.lime,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
        Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.only(right: 4, bottom: 170),
            child: Text('© OpenStreetMap contributors',
                style: TextStyle(fontSize: 9, color: AppColors.textSecondary)),
          ),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = active
        ? AppColors.lime
        : (enabled ? AppColors.textPrimary : AppColors.textSecondary);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(color: color, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.background.withValues(alpha: 0.92),
            shape: BoxShape.circle,
          ),
          child: Icon(icon),
        ),
      );
}
