import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../app_state.dart';
import '../../services/heart_rate.dart';
import '../../services/interval_workout.dart';
import '../../services/route_guide.dart';
import '../../services/run_tracker.dart';
import '../../services/voice_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/music_player_bar.dart';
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
                style: TextStyle(color: AppColors.textSecondary),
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
                child: Text('Hủy, không lưu',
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
          listenable: Listenable.merge(
              [_tracker, AppState.instance, IntervalController.instance]),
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
                      polylines: [
                        // cung đường cần chạy theo (vẽ mờ phía dưới)
                        if (t.route != null)
                          Polyline(
                            points: t.route!.points,
                            color: AppColors.lime.withValues(alpha: 0.45),
                            strokeWidth: 9,
                          ),
                        ...RunMap.routeLines(t.points,
                            color: const Color(0xFF3B82F6)),
                      ],
                      marker: pos,
                      ghostMarker: t.ghostPosition,
                      startMarker:
                          t.points.isEmpty ? null : t.points.first.position,
                      onMapReady: () {
                        _mapReady = true;
                        _onUpdate();
                      },
                    ),
                  ),
                ),

                // Chỉ dẫn rẽ (nếu chạy theo cung đường) + trạng thái GPS
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(
                      children: [
                        if (IntervalController.instance.active) ...[
                          const _IntervalBanner(),
                          const SizedBox(height: 10),
                        ],
                        if (t.guideState != null) ...[
                          _GuideBanner(state: t.guideState!),
                          const SizedBox(height: 10),
                        ],
                        if (t.ghost != null && t.ghostGap != null) ...[
                          _GhostBanner(
                            label: t.ghost!.label,
                            gap: t.ghostGap!,
                            gapSec: t.ghostGapSec,
                          ),
                          const SizedBox(height: 10),
                        ],
                        _GpsPill(
                          quality: t.gpsQuality,
                          paused: paused,
                          error: t.error,
                        ),
                      ],
                    ),
                  ),
                ),

                // Nút giọng nói + về vị trí, ngay trên bảng số liệu
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 16, bottom: 12),
                        child: Column(
                          children: [
                            FloatingActionButton.small(
                              heroTag: 'voice',
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppState.instance.voiceEnabled
                                  ? AppColors.lime
                                  : AppColors.textSecondary,
                              tooltip: 'Giọng nói',
                              onPressed: () {
                                final on = !AppState.instance.voiceEnabled;
                                AppState.instance.setVoice(enabled: on);
                                if (on) {
                                  VoiceService.instance.speak('Đã bật giọng nói.');
                                } else {
                                  VoiceService.instance.stop();
                                }
                              },
                              child: Icon(AppState.instance.voiceEnabled
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded),
                            ),
                            const SizedBox(height: 8),
                            FloatingActionButton.small(
                              heroTag: 'recenter',
                              backgroundColor: AppColors.surface,
                              foregroundColor: _follow
                                  ? AppColors.lime
                                  : AppColors.textPrimary,
                              onPressed: _recenter,
                              child: const Icon(Icons.my_location_rounded),
                            ),
                          ],
                        ),
                      ),
                      _BottomPanel(
                        guide: t.guideState,
                        elapsed: t.elapsed,
                        distance: t.distance,
                        pace: t.currentPace ?? t.avgPace,
                        heartRate: t.heartRate,
                        cadence: t.cadence,
                        paused: paused,
                        onPause: t.pause,
                        onResume: t.resume,
                        onStop: _confirmStop,
                      ),
                    ],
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
    this.guide,
    this.heartRate,
    this.cadence,
    required this.elapsed,
    required this.distance,
    required this.pace,
    required this.paused,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  final GuideState? guide;
  final int? heartRate;
  final int? cadence;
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
      decoration: BoxDecoration(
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
            const SizedBox(height: 16),
            if (guide != null) ...[
              _RouteProgress(state: guide!),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                _Metric(value: Fmt.duration(elapsed), label: 'Thời gian'),
                _Metric(value: Fmt.km(distance), label: 'Km'),
                _Metric(value: Fmt.pace(pace), label: 'Pace /km'),
              ],
            ),
            const SizedBox(height: 14),
            _BodyRow(heartRate: heartRate, cadence: cadence),
            const SizedBox(height: 12),
            const MusicPlayerBar(compact: true),
            const SizedBox(height: 18),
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
              Text('Đã tạm dừng',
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
                style: TextStyle(color: AppColors.textSecondary)),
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

/// Thanh tiến độ cung đường: đã đi / tổng, còn lại.
class _RouteProgress extends StatelessWidget {
  const _RouteProgress({required this.state});
  final GuideState state;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            children: [
              Text(
                '${Fmt.km(state.progress, decimals: 1)} / ${Fmt.km(state.total, decimals: 1)} km',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                state.finished
                    ? 'Hoàn thành'
                    : 'Còn ${Fmt.km(state.remaining, decimals: 1)} km',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: state.fraction,
              minHeight: 8,
              backgroundColor: AppColors.surfaceLight,
              color: AppColors.lime,
            ),
          ),
        ],
      );
}

/// Khung chỉ dẫn phía trên: chỗ rẽ tiếp theo / lệch đường / hoàn thành.
class _GuideBanner extends StatelessWidget {
  const _GuideBanner({required this.state});
  final GuideState state;

  static IconData _icon(TurnDirection d) => switch (d) {
        TurnDirection.slightLeft => Icons.turn_slight_left_rounded,
        TurnDirection.left => Icons.turn_left_rounded,
        TurnDirection.sharpLeft => Icons.turn_sharp_left_rounded,
        TurnDirection.slightRight => Icons.turn_slight_right_rounded,
        TurnDirection.right => Icons.turn_right_rounded,
        TurnDirection.sharpRight => Icons.turn_sharp_right_rounded,
        TurnDirection.uTurn => Icons.u_turn_left_rounded,
      };

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final String big;
    late final String small;
    var bg = AppColors.lime;
    var fg = AppColors.textOnLime;

    if (state.finished) {
      icon = Icons.flag_rounded;
      big = 'Đã tới đích!';
      small = 'Bạn đã hoàn thành cung đường 🎉';
    } else if (state.offRoute) {
      icon = Icons.wrong_location_rounded;
      big = 'Lệch cung đường';
      small = 'Cách khoảng ${(state.distanceToRoute / 10).round() * 10} m — '
          'quay lại đường màu xanh';
      bg = AppColors.coral;
      fg = Colors.white;
    } else if (state.nextTurn != null && state.distanceToTurn != null) {
      final d = state.distanceToTurn!;
      icon = _icon(state.nextTurn!.direction);
      big = d < 1000 ? '${(d / 10).round() * 10} m' : '${Fmt.km(d, decimals: 1)} km';
      small = state.nextTurn!.direction.text;
    } else {
      icon = Icons.straight_rounded;
      big = '${Fmt.km(state.remaining, decimals: 1)} km';
      small = 'Đi thẳng tới đích';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 18, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, size: 44, color: fg),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(big,
                    style: TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800, color: fg)),
                Text(small,
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600, color: fg)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Hàng nhịp tim (kèm Zone) và cadence.
class _BodyRow extends StatelessWidget {
  const _BodyRow({required this.heartRate, required this.cadence});
  final int? heartRate;
  final int? cadence;

  @override
  Widget build(BuildContext context) {
    final hr = heartRate;
    final zone = hr == null ? null : HeartZones.zoneOf(hr);
    final zoneColor = zone == null ? AppColors.textSecondary : HeartZones.colorOf(zone);
    return Row(
      children: [
        Icon(Icons.favorite_rounded, color: AppColors.coral, size: 20),
        const SizedBox(width: 6),
        Text(hr == null ? '--' : '$hr',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        Text(' bpm', style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(width: 8),
        if (zone != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: zoneColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('Z$zone · ${HeartZones.names[zone - 1]}',
                style: TextStyle(
                    color: zoneColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
        const Spacer(),
        Icon(Icons.directions_walk_rounded,
            color: AppColors.textSecondary, size: 18),
        const SizedBox(width: 4),
        Text(cadence == null ? '--' : '$cadence',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        Text(' spm',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      ],
    );
  }
}

/// Dải "đua với chính mình": dẫn trước / bị bỏ lại bao nhiêu mét.
class _GhostBanner extends StatelessWidget {
  const _GhostBanner({required this.label, required this.gap, this.gapSec});
  final String label;
  final double gap;
  final double? gapSec;

  @override
  Widget build(BuildContext context) {
    final m = (gap.abs() / 5).round() * 5;
    final even = m < 5;
    final ahead = gap > 0;
    final color = even
        ? AppColors.zone2
        : (ahead ? AppColors.lime : AppColors.coral);
    final text = even
        ? 'Ngang bằng $label'
        : (ahead ? 'Nhanh hơn $label $m m' : 'Chậm hơn $label $m m');
    final sec = gapSec;
    final secText = sec == null || sec.abs() < 1
        ? null
        : '${sec > 0 ? '−' : '+'}${Fmt.duration(Duration(seconds: sec.abs().round()))}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 1.5),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          const Text('👻', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Icon(
            even
                ? Icons.drag_handle_rounded
                : (ahead
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded),
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800, color: color)),
          ),
          if (secText != null)
            Text(secText,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

/// Dải hướng dẫn chạy biến tốc: đoạn hiện tại, đếm ngược, lần mấy.
class _IntervalBanner extends StatelessWidget {
  const _IntervalBanner();

  @override
  Widget build(BuildContext context) {
    final c = IntervalController.instance;
    final s = c.step;
    if (s == null) {
      return _box(
        AppColors.lime,
        Row(
          children: [
            Icon(Icons.emoji_events_rounded, color: AppColors.lime, size: 30),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Hoàn thành bài biến tốc! Bấm ■ để lưu.',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
    }
    final color = s.kind.color;
    final remain = s.byDistance
        ? '${c.remaining.round()} m'
        : _clockText(c.remaining.ceil());
    final next = c.nextStep;
    final pace = c.stepPace;

    return _box(
      color,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.kind.banner,
                      style: TextStyle(
                          color: color,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1)),
                  if (s.rep > 0)
                    Text(
                        s.kind == IntervalKind.work
                            ? 'Lần ${s.rep}/${c.totalReps}'
                            : 'Sau lần ${s.rep}/${c.totalReps}',
                        style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700)),
                ],
              ),
              const Spacer(),
              Text(remain,
                  style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()])),
              IconButton(
                tooltip: 'Bỏ qua đoạn này',
                onPressed: c.skip,
                icon: Icon(Icons.skip_next_rounded,
                    color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: c.stepProgress,
              minHeight: 8,
              backgroundColor: AppColors.surfaceLight,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (pace != null && s.kind == IntervalKind.work)
                Text('Pace đoạn ${Fmt.pace(pace)} /km',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (next != null)
                Text(
                    'Tiếp: ${next.kind.label} ${next.targetText}',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  static String _clockText(int s) =>
      '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  Widget _box(Color color, Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color, width: 2),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 3)),
          ],
        ),
        child: child,
      );
}
