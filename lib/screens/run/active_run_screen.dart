import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../services/run_tracker.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/run_map.dart';
import 'run_summary_screen.dart';

/// Màn đang chạy: bản đồ theo dõi + thời gian, km, pace + nút điều khiển.
class ActiveRunScreen extends StatefulWidget {
  const ActiveRunScreen({super.key});

  @override
  State<ActiveRunScreen> createState() => _ActiveRunScreenState();
}

class _ActiveRunScreenState extends State<ActiveRunScreen> {
  final _tracker = RunTracker.instance;
  final _mapController = MapController();
  bool _mapReady = false;
  bool _follow = true; // bản đồ tự đi theo vị trí

  @override
  void initState() {
    super.initState();
    _tracker.addListener(_onUpdate);
  }

  @override
  void dispose() {
    _tracker.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    final pos = _tracker.current;
    if (_follow && _mapReady && pos != null) {
      _mapController.move(pos, _mapController.camera.zoom);
    }
  }

  void _recenter() {
    setState(() => _follow = true);
    final pos = _tracker.current;
    if (_mapReady && pos != null) _mapController.move(pos, 17);
  }

  Future<void> _confirmStop() async {
    _tracker.pause();
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Kết thúc buổi chạy?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                '${Fmt.km(_tracker.distance)} km · ${Fmt.duration(_tracker.elapsed)}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              _SheetButton(
                label: 'Lưu buổi chạy',
                color: AppColors.lime,
                textColor: AppColors.textOnLime,
                onTap: () => Navigator.pop(ctx, 'save'),
              ),
              const SizedBox(height: 10),
              _SheetButton(
                label: 'Chạy tiếp',
                color: AppColors.surfaceLight,
                textColor: AppColors.textPrimary,
                onTap: () => Navigator.pop(ctx, 'resume'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'discard'),
                child: const Text('Hủy, không lưu',
                    style: TextStyle(color: AppColors.coral)),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted) return;
    switch (action) {
      case 'save':
        final run = _tracker.finish();
        if (run == null) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Buổi chạy quá ngắn nên không được lưu.'),
          ));
          Navigator.pop(context);
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => RunSummaryScreen(run: run)),
          );
        }
      case 'discard':
        _tracker.discard();
        Navigator.pop(context);
      default:
        _tracker.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // không cho thoát bằng nút Back khi đang chạy
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmStop();
      },
      child: Scaffold(
        body: ListenableBuilder(
          listenable: _tracker,
          builder: (context, _) {
            final t = _tracker;
            final pos = t.current;
            final paused = t.status == RunStatus.paused;

            return Stack(
              children: [
                Positioned.fill(
                  child: Listener(
                    // người dùng kéo bản đồ → tắt tự đi theo
                    onPointerDown: (_) {
                      if (_follow) setState(() => _follow = false);
                    },
                    child: RunMap(
                      controller: _mapController,
                      center: pos ?? RunTracker.demoRoute.first,
                      zoom: 17,
                      polylines: RunMap.routeLines(t.points,
                          color: const Color(0xFF3B82F6)),
                      marker: pos,
                      startMarker:
                          t.points.isEmpty ? null : t.points.first.position,
                      onMapReady: () {
                        _mapReady = true;
                        _onUpdate();
                      },
                    ),
                  ),
                ),

                // Trạng thái GPS
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: _GpsPill(
                        quality: t.gpsQuality,
                        paused: paused,
                        error: t.error,
                      ),
                    ),
                  ),
                ),

                // Nút về vị trí
                Positioned(
                  right: 16,
                  bottom: 300,
                  child: FloatingActionButton.small(
                    heroTag: 'recenter',
                    backgroundColor: AppColors.surface,
                    foregroundColor:
                        _follow ? AppColors.lime : AppColors.textPrimary,
                    onPressed: _recenter,
                    child: const Icon(Icons.my_location_rounded),
                  ),
                ),

                // Bảng số liệu + nút điều khiển
                Align(
                  alignment: Alignment.bottomCenter,
                  child: _BottomPanel(
                    elapsed: t.elapsed,
                    distance: t.distance,
                    pace: t.currentPace ?? t.avgPace,
                    paused: paused,
                    onPause: t.pause,
                    onResume: t.resume,
                    onStop: _confirmStop,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.elapsed,
    required this.distance,
    required this.pace,
    required this.paused,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  final Duration elapsed;
  final double distance;
  final double? pace;
  final bool paused;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _Metric(value: Fmt.duration(elapsed), label: 'Thời gian'),
                _Metric(value: Fmt.km(distance), label: 'Km'),
                _Metric(value: Fmt.pace(pace), label: 'Pace /km'),
              ],
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _RoundButton(
                  size: 64,
                  color: AppColors.surfaceLight,
                  icon: Icons.stop_rounded,
                  iconColor: AppColors.coral,
                  onTap: onStop,
                ),
                const SizedBox(width: 28),
                _RoundButton(
                  size: 92,
                  color: paused ? AppColors.lime : AppColors.coral,
                  icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  iconColor: AppColors.textOnLime,
                  onTap: paused ? onResume : onPause,
                ),
                const SizedBox(width: 92), // cân đối với nút dừng
              ],
            ),
            if (paused) ...[
              const SizedBox(height: 12),
              const Text('Đã tạm dừng',
                  style: TextStyle(color: AppColors.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()])),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.size,
    required this.color,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });
  final double size;
  final Color color;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, color: iconColor, size: size * 0.45),
          ),
        ),
      );
}

class _GpsPill extends StatelessWidget {
  const _GpsPill({required this.quality, required this.paused, this.error});
  final GpsQuality quality;
  final bool paused;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (quality) {
      GpsQuality.demo => ('Demo · GPS giả lập', AppColors.lime),
      GpsQuality.good => ('GPS tốt', const Color(0xFF22C55E)),
      GpsQuality.fair => ('GPS trung bình', AppColors.zone4),
      GpsQuality.weak => ('GPS yếu', AppColors.coral),
      GpsQuality.searching => ('Đang tìm GPS...', AppColors.zone4),
    };
    final label = error ?? '${paused ? 'Tạm dừng' : 'Đang ghi'} · $text';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: error != null ? AppColors.coral : color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 54,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: textColor,
            shape: const StadiumBorder(),
            textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          onPressed: onTap,
          child: Text(label),
        ),
      );
}
