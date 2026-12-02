import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/run_models.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/pace_colors.dart';
import '../../widgets/run_map.dart';

/// Phân tích sau buổi chạy: lộ trình / heatmap pace, số liệu, pace theo km.
class RunSummaryScreen extends StatefulWidget {
  const RunSummaryScreen({super.key, required this.run});
  final RunSession run;

  @override
  State<RunSummaryScreen> createState() => _RunSummaryScreenState();
}

class _RunSummaryScreenState extends State<RunSummaryScreen> {
  bool _heatmap = true;
  late final _SpeedRange _range = _SpeedRange.from(widget.run.points);
  late final List<Polyline> _heatLines = _buildHeatLines();
  late final List<Polyline> _routeLines =
      RunMap.routeLines(widget.run.points, color: const Color(0xFF3B82F6));

  /// Tô màu từng đoạn ngắn (4 điểm) theo tốc độ trung bình của đoạn đó.
  List<Polyline> _buildHeatLines() {
    final pts = widget.run.points;
    final speeds = _smoothedSpeeds(pts);
    final lines = <Polyline>[];
    const chunk = 4;
    var i = 0;
    while (i < pts.length - 1) {
      final end = math.min(i + chunk, pts.length - 1);
      final part = <LatLng>[];
      var sum = 0.0;
      var crossesSegment = false;
      for (var j = i; j <= end; j++) {
        if (j > i && pts[j].segment != pts[i].segment) {
          crossesSegment = true;
          break;
        }
        part.add(pts[j].position);
        sum += speeds[j];
      }
      if (part.length >= 2) {
        lines.add(Polyline(
          points: part,
          color: PaceColors.at(_range.normalize(sum / part.length)),
          strokeWidth: 7,
        ));
      }
      // nếu gặp chỗ tạm dừng thì bắt đầu đoạn mới ngay tại đó
      i = crossesSegment ? i + part.length : end;
    }
    return lines;
  }

  /// Làm mượt tốc độ bằng trung bình 7 điểm xung quanh.
  static List<double> _smoothedSpeeds(List<TrackPoint> pts) {
    return List.generate(pts.length, (i) {
      var sum = 0.0;
      var n = 0;
      for (var j = math.max(1, i - 3); j <= math.min(pts.length - 1, i + 3); j++) {
        if (pts[j].segment == pts[i].segment) {
          sum += pts[j].speed;
          n++;
        }
      }
      return n == 0 ? 0.0 : sum / n;
    });
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final positions = run.points.map((p) => p.position).toList();

    return Scaffold(
      body: Column(
        children: [
          // ------- Bản đồ -------
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.42,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RunMap(
                    center: positions.isNotEmpty
                        ? positions.first
                        : const LatLng(10.7769, 106.7009),
                    fitPoints: positions,
                    polylines: _heatmap ? _heatLines : _routeLines,
                    startMarker: positions.isNotEmpty ? positions.first : null,
                    marker: positions.isNotEmpty ? positions.last : null,
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        _CircleIcon(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.pop(context),
                        ),
                        const Spacer(),
                        _Toggle(
                          heatmap: _heatmap,
                          onChanged: (v) => setState(() => _heatmap = v),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_heatmap)
                  Positioned(
                    left: 16,
                    bottom: 16,
                    child: _Legend(range: _range),
                  ),
              ],
            ),
          ),

          // ------- Số liệu -------
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              children: [
                Text(
                  '${run.name} · ${Fmt.km(run.distance, decimals: 1)} km',
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '${Fmt.date(run.startTime)}/${run.startTime.year} · '
                  '${Fmt.time(run.startTime)}'
                  '${run.simulated ? ' · ghi bằng chế độ demo' : ''}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _Stat(Fmt.duration(run.duration), 'Thời gian'),
                          _Stat(Fmt.km(run.distance), 'Km'),
                          _Stat(Fmt.pace(run.avgPace), 'Pace TB'),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          _Stat('${run.calories}', 'Kcal', small: true),
                          _Stat(
                            run.duration.inSeconds == 0
                                ? '0'
                                : (run.distance / run.duration.inSeconds * 3.6)
                                    .toStringAsFixed(1)
                                    .replaceAll('.', ','),
                            'Km/h TB',
                            small: true,
                          ),
                          _Stat(
                            Fmt.pace(_range.fastPace),
                            'Pace nhanh nhất',
                            small: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Text('Pace theo km',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                _KmPaceBars(paces: run.kmPaces, range: _range),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================================

/// Khoảng tốc độ (bỏ 5% thấp nhất & cao nhất để tránh nhiễu GPS).
class _SpeedRange {
  _SpeedRange(this.slow, this.fast);
  final double slow; // m/s
  final double fast; // m/s

  factory _SpeedRange.from(List<TrackPoint> pts) {
    final s = pts.map((p) => p.speed).where((v) => v > 0.5).toList()..sort();
    if (s.length < 5) return _SpeedRange(2.0, 4.0);
    final lo = s[(s.length * 0.05).floor()];
    final hi = s[(s.length * 0.95).floor().clamp(0, s.length - 1)];
    return hi - lo < 0.2 ? _SpeedRange(lo - 0.3, hi + 0.3) : _SpeedRange(lo, hi);
  }

  double normalize(double speed) => (speed - slow) / (fast - slow);

  double get slowPace => 1000 / slow;
  double get fastPace => 1000 / fast;
}

class _KmPaceBars extends StatelessWidget {
  const _KmPaceBars({required this.paces, required this.range});
  final List<KmPace> paces;
  final _SpeedRange range;

  @override
  Widget build(BuildContext context) {
    if (paces.isEmpty) {
      return const Text(
        'Chạy trên 100 m để xem pace theo km.',
        style: TextStyle(color: AppColors.textSecondary),
      );
    }

    // Cột cao hơn = chạy nhanh hơn
    final speeds = paces.map((p) => 1000 / p.secPerKm).toList();
    final maxS = speeds.reduce(math.max);
    final minS = speeds.reduce(math.min);

    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < paces.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(Fmt.pace(paces[i].secPerKm),
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0.0,
                        end: maxS - minS < 0.01
                            ? 1.0
                            : 0.45 + 0.55 * (speeds[i] - minS) / (maxS - minS),
                      ),
                      duration: Duration(milliseconds: 500 + i * 80),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => Container(
                        height: 120 * v,
                        decoration: BoxDecoration(
                          color: PaceColors.at(range.normalize(speeds[i])),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      paces[i].partialKm == null
                          ? paces[i].label
                          : '${Fmt.km(paces[i].partialKm! * 1000, decimals: 1)}km',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.range});
  final _SpeedRange range;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 150,
              height: 8,
              decoration: BoxDecoration(
                gradient: PaceColors.gradient,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 150,
              child: Row(
                children: [
                  Text(Fmt.pace(range.slowPace),
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  const Spacer(),
                  Text('${Fmt.pace(range.fastPace)} /km',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.heatmap, required this.onChanged});
  final bool heatmap;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, bool value) => GestureDetector(
          onTap: () => onChanged(value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: heatmap == value ? AppColors.lime : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: heatmap == value
                    ? AppColors.textOnLime
                    : AppColors.textPrimary,
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [item('Lộ trình', false), item('Heatmap', true)],
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.background.withValues(alpha: 0.9),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon),
          ),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.small = false});
  final String value;
  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: small ? 20 : 30,
                  fontWeight: FontWeight.w800,
                  color: small ? AppColors.textPrimary : AppColors.lime,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 13)),
          ],
        ),
      );
}
