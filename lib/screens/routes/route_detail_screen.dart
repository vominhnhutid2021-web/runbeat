import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../models/saved_route.dart';
import '../../services/ghost_runner.dart';
import '../../services/route_guide.dart';
import '../../services/route_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/geo.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/elevation_chart.dart';
import '../../widgets/run_map.dart';
import '../run/run_launcher.dart';
import 'route_widgets.dart';
import 'share_route_sheet.dart';

/// Chi tiết một cung đường: bản đồ, số liệu, độ cao, chạy theo, chia sẻ.
class RouteDetailScreen extends StatefulWidget {
  const RouteDetailScreen({super.key, required this.routeId});
  final String routeId;

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  bool _demo = false;
  int _speed = 5;
  bool _starting = false;

  /// Đua với: 'none' | 'last' | 'best'
  String _ghostMode = 'last';

  Future<void> _run(SavedRoute route, {GhostRunner? ghost}) async {
    setState(() => _starting = true);
    try {
      await launchRun(context,
          demo: _demo, speed: _speed, route: route, ghost: ghost);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _edit(SavedRoute route) async {
    final result = await showSaveRouteSheet(
      context,
      title: 'Sửa cung đường',
      initialName: route.name,
      initialType: route.type,
    );
    if (result == null) return;
    RouteStore.instance.update(route.copyWith(name: result.$1, type: result.$2));
  }

  Future<void> _delete(SavedRoute route) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Xóa cung đường?'),
        content: Text('"${route.name}" sẽ bị xóa khỏi máy và tài khoản.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Hủy',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: AppColors.coral)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.pop(context);
    RouteStore.instance.remove(route.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RouteStore.instance,
      builder: (context, _) {
        final route = RouteStore.instance.byId(widget.routeId);
        if (route == null) return const Scaffold(); // vừa bị xóa
        final guide = RouteGuide(route);
        // các lần đã chạy trọn cung đường này (tính một lần cho cả 3 chỗ dùng)
        final onRoute = GhostRunner.runsOn(route);
        final lastGhost = GhostRunner.last(route, onRoute);
        final bestGhost = GhostRunner.best(route, onRoute);
        final runCount = onRoute.length;
        final ghost = switch (_ghostMode) {
          'last' => lastGhost,
          'best' => bestGhost,
          _ => null,
        };
        final gain = route.elevationGain;
        final grade = route.avgGrade;

        return Scaffold(
          body: Column(
            children: [
              // ---------- Bản đồ ----------
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.40,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RunMap(
                        center: route.points.first,
                        fitPoints: route.points,
                        polylines: [
                          Polyline(
                            points: route.points,
                            color: AppColors.lime,
                            strokeWidth: 6,
                          ),
                        ],
                        startMarker: route.points.first,
                        marker: route.isLoop ? null : route.points.last,
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            _MapButton(
                              icon: Icons.arrow_back_rounded,
                              onTap: () => Navigator.pop(context),
                            ),
                            const Spacer(),
                            _MapButton(
                              icon: Icons.share_rounded,
                              onTap: () => showShareRouteSheet(context, route),
                            ),
                            const SizedBox(width: 10),
                            PopupMenuButton<String>(
                              color: AppColors.surface,
                              onSelected: (v) {
                                if (v == 'edit') _edit(route);
                                if (v == 'delete') _delete(route);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Đổi tên / loại')),
                                PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Xóa cung đường',
                                        style:
                                            TextStyle(color: AppColors.coral))),
                              ],
                              child: const _MapButton(icon: Icons.more_vert),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ---------- Thông tin ----------
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(route.name,
                              style: const TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.w800)),
                        ),
                        RouteTypeBadge(type: route.type),
                      ],
                    ),
                    if (route.sample) ...[
                      const SizedBox(height: 4),
                      Text('Cung đường mẫu · tọa độ gần đúng',
                          style: TextStyle(color: AppColors.textSecondary)),
                    ],
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          _Stat(Fmt.km(route.distance), 'Km'),
                          _Stat(gain == null ? '—' : '+${gain.round()}',
                              'Leo (m)'),
                          _Stat(
                              grade == null
                                  ? '—'
                                  : '${grade.toStringAsFixed(1).replaceAll('.', ',')}%',
                              'Độ dốc TB'),
                          _Stat('${guide.turns.length}', 'Chỗ rẽ'),
                        ],
                      ),
                    ),
                    if (route.elevations != null &&
                        route.elevations!.length >= 2) ...[
                      const SizedBox(height: 20),
                      const Text('Độ cao',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      ElevationChart(
                        elevations: route.elevations!,
                        distances: Geo.cumulative(route.points),
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      Text(
                        'Chưa có dữ liệu độ cao. Lưu cung đường từ một buổi chạy GPS để có độ dốc.',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _GhostPicker(
                      last: lastGhost,
                      best: bestGhost,
                      runCount: runCount,
                      mode: _ghostMode,
                      onChanged: (m) => setState(() => _ghostMode = m),
                    ),
                    const SizedBox(height: 16),
                    DemoToggle(
                      enabled: _demo,
                      speed: _speed,
                      onEnabled: (v) => setState(() => _demo = v),
                      onSpeed: (v) => setState(() => _speed = v),
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                  child: PrimaryButton(
                    label: _starting
                        ? 'Đang chuẩn bị...'
                        : 'Chạy theo cung đường',
                    uppercase: true,
                    onPressed:
                        _starting ? null : () => _run(route, ghost: ghost),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final circle = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        shape: BoxShape.circle,
      ),
      child: Icon(icon),
    );
    // onTap == null: nút nằm trong PopupMenuButton, để menu tự xử lý chạm
    return onTap == null
        ? circle
        : GestureDetector(onTap: onTap, child: circle);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.lime)),
            ),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12)),
          ],
        ),
      );
}

/// Chọn lần chạy cũ để đua cùng ("bóng ma").
class _GhostPicker extends StatelessWidget {
  const _GhostPicker({
    required this.last,
    required this.best,
    required this.runCount,
    required this.mode,
    required this.onChanged,
  });
  final GhostRunner? last;
  final GhostRunner? best;
  final int runCount;
  final String mode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = last;
    final b = best;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('👻', style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Đua với chính mình',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              if (runCount > 0)
                Text('Đã chạy $runCount lần',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          if (l == null)
            Text(
              'Chạy hết cung đường này một lần để mở chế độ đua với chính mình. '
              'Lần sau app sẽ cho bạn biết đang nhanh hay chậm hơn lần trước bao nhiêu mét.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            )
          else ...[
            Text(
              'Bóng ma chạy lại đúng tốc độ lần cũ. App báo bằng giọng nói '
              'bạn đang hơn hay kém bao nhiêu mét.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 10),
            _option('last', 'Lần trước', l.subtitle),
            if (b != null && b.run.id != l.run.id)
              _option('best', 'Kỷ lục', b.subtitle)
            else if (b != null)
              _option('best', 'Kỷ lục', 'Lần trước cũng là kỷ lục của bạn'),
            _option('none', 'Không đua', 'Chạy theo cung đường bình thường'),
          ],
        ],
      ),
    );
  }

  Widget _option(String value, String title, String sub) {
    final sel = mode == value;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onChanged(value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              sel
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: sel ? AppColors.lime : AppColors.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(sub,
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
