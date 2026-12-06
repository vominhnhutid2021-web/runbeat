import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../models/run_models.dart';
import '../../services/permission_service.dart';
import '../../services/run_history.dart';
import '../../services/run_tracker.dart';
import '../../services/training_plan.dart';
import '../../services/interval_workout.dart';
import 'interval_screen.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/music_player_bar.dart';
import '../../widgets/run_map.dart';
import 'run_launcher.dart';
import 'run_summary_screen.dart';

/// Tab "Chạy": xem vị trí hiện tại, bật chế độ demo, bắt đầu chạy,
/// và danh sách buổi chạy gần đây.
class RunTab extends StatefulWidget {
  const RunTab({super.key});

  @override
  State<RunTab> createState() => _RunTabState();
}

class _RunTabState extends State<RunTab> {
  static const _defaultCenter = LatLng(10.7769, 106.7009); // Q.1, TP.HCM

  final _mapController = MapController();
  bool _mapReady = false;
  LatLng? _myLocation;
  bool _demoMode = false;
  int _demoSpeed = 1;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _loadLocation();
  }

  Future<void> _loadLocation() async {
    if (!await PermissionService.isLocationGranted()) return;
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) _setLocation(LatLng(last.latitude, last.longitude));
      final now = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      _setLocation(LatLng(now.latitude, now.longitude));
    } catch (_) {
      // Không lấy được vị trí (máy ảo chưa đặt vị trí...) — giữ bản đồ mặc định
    }
  }

  void _setLocation(LatLng p) {
    if (!mounted) return;
    setState(() => _myLocation = p);
    if (_mapReady && !_demoMode) _mapController.move(p, 16);
  }

  void _toggleDemo(bool value) {
    setState(() => _demoMode = value);
    if (!_mapReady) return;
    if (value) {
      _mapController.move(RunTracker.demoRoute.first, 15.5);
    } else {
      _mapController.move(_myLocation ?? _defaultCenter, 16);
    }
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await launchRun(context, demo: _demoMode, speed: _demoSpeed);
      _loadLocation(); // cập nhật lại vị trí sau khi chạy xong
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = _demoMode
        ? RunTracker.demoRoute.first
        : (_myLocation ?? _defaultCenter);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        children: [
          const Text('Chạy',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),

          // Bài hôm nay trong giáo án (nếu có)
          ListenableBuilder(
            listenable: TrainingPlanService.instance,
            builder: (context, _) {
              final plan = TrainingPlanService.instance;
              final w = plan.hasPlan ? plan.todayWorkout : null;
              if (w == null || plan.statusOf(w) != WorkoutStatus.today) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: GestureDetector(
                 onTap: w.type == WorkoutType.interval
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => IntervalScreen(
                              suggested: IntervalWorkout.fromDescription(
                                  w.desc,
                                  name: 'Giáo án · tuần ${w.week + 1}'),
                            ),
                          ),
                        )
                    : null,
                 child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: w.type.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: w.type.color.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Icon(w.type.icon, color: w.type.color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Bài hôm nay: ${w.title}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            Text(
                                w.type == WorkoutType.interval
                                    ? 'Chạm để mở hướng dẫn biến tốc ›'
                                    : '${w.type.zone} · chạy đủ 80% là tự đánh dấu xong',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                 ),
                ),
              );
            },
          ),

          // Bản đồ xem trước
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 300,
              child: Stack(
                children: [
                  RunMap(
                    controller: _mapController,
                    center: center,
                    zoom: _demoMode ? 15.5 : 16,
                    marker: _demoMode ? null : _myLocation,
                    polylines: _demoMode
                        ? [
                            Polyline(
                              points: RunTracker.demoRoute,
                              color: AppColors.lime.withValues(alpha: 0.5),
                              strokeWidth: 4,
                            ),
                          ]
                        : const [],
                    onMapReady: () => _mapReady = true,
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _StatusPill(
                      text: _demoMode
                          ? 'Demo · vòng hồ Tao Đàn'
                          : (_myLocation == null
                              ? 'Đang tìm vị trí...'
                              : 'Đã có vị trí'),
                      color: _demoMode
                          ? AppColors.lime
                          : (_myLocation == null
                              ? AppColors.zone4
                              : const Color(0xFF22C55E)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Chế độ demo
          Container(
            padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Chế độ demo',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                          SizedBox(height: 2),
                          Text('Giả lập GPS để thử trên máy ảo',
                              style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    Switch(
                      value: _demoMode,
                      activeThumbColor: AppColors.textOnLime,
                      activeTrackColor: AppColors.lime,
                      onChanged: _toggleDemo,
                    ),
                  ],
                ),
                if (_demoMode)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8, right: 10),
                    child: Row(
                      children: [
                        Text('Tốc độ tua',
                            style: TextStyle(color: AppColors.textSecondary)),
                        const Spacer(),
                        for (final s in const [1, 5, 10])
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _SpeedChip(
                              label: 'x$s',
                              selected: _demoSpeed == s,
                              onTap: () => setState(() => _demoSpeed = s),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Mở nhạc trước khi chạy
          const MusicPlayerBar(),
          const SizedBox(height: 20),
          PrimaryButton(
            label: _starting ? 'Đang chuẩn bị...' : 'Bắt đầu chạy',
            uppercase: true,
            onPressed: _starting ? null : _start,
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Chạy biến tốc',
            icon: Icons.bolt_rounded,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const IntervalScreen()),
            ),
          ),
          const SizedBox(height: 32),

          // Lịch sử
          ListenableBuilder(
            listenable: RunHistory.instance,
            builder: (context, _) {
              final runs = RunHistory.instance.runs;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Buổi chạy gần đây',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  if (runs.isEmpty)
                    Text(
                      'Chưa có buổi chạy nào. Bấm Bắt đầu chạy để thử nhé!',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  for (final r in runs) _RunListItem(run: r),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _RunListItem extends StatelessWidget {
  const _RunListItem({required this.run});
  final RunSession run;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => RunSummaryScreen(run: run)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.lime.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.directions_run_rounded,
                      color: AppColors.lime),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${run.name} · ${Fmt.km(run.distance)} km'
                        '${run.simulated ? ' (demo)' : ''}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${Fmt.date(run.startTime)} ${Fmt.time(run.startTime)}'
                        ' · ${Fmt.duration(run.duration)}'
                        ' · ${Fmt.pace(run.avgPace)} /km',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(text,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _SpeedChip extends StatelessWidget {
  const _SpeedChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.textOnLime : AppColors.textPrimary,
            ),
          ),
        ),
      );
}
