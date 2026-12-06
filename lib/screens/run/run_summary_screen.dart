import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/run_models.dart';
import '../../app_state.dart';
import '../../models/saved_route.dart';
import '../../services/achievements.dart';
import '../../services/heart_rate.dart';
import '../../services/voice_service.dart';
import '../../services/route_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/pace_colors.dart';
import '../../widgets/run_map.dart';
import '../../widgets/share_image_sheet.dart';
import 'photo_share_screen.dart';
import '../../services/interval_workout.dart';
import '../challenges/challenges_tab.dart' show MedalIcon;
import '../onboarding/welcome_screen.dart' show AppLogo;
import '../routes/route_detail_screen.dart';
import '../routes/route_widgets.dart';

/// Phân tích sau buổi chạy: lộ trình / heatmap pace, số liệu, pace theo km.
class RunSummaryScreen extends StatefulWidget {
  const RunSummaryScreen({super.key, required this.run});
  final RunSession run;

  @override
  State<RunSummaryScreen> createState() => _RunSummaryScreenState();
}

class _RunSummaryScreenState extends State<RunSummaryScreen> {
  bool _heatmap = true;
  late final List<double> _speeds = _smoothedSpeeds(widget.run.points);
  late final _SpeedRange _range = _SpeedRange.from(_speeds);

  /// Pace nhanh nhất trên một đoạn liền ≥ 200 m (không bị GPS nhảy làm sai).
  late final double? _bestPace = _bestPaceOver(widget.run.points, 200);
  late final List<Polyline> _heatLines = _buildHeatLines();
  late final List<Polyline> _routeLines =
      RunMap.routeLines(widget.run.points, color: const Color(0xFF3B82F6));

  @override
  void initState() {
    super.initState();
    // Sau khi chạy xong: chúc mừng huy chương mới (nếu có)
    WidgetsBinding.instance.addPostFrameCallback((_) => _celebrateMedals());
  }

  Future<void> _celebrateMedals() async {
    final fresh = ChallengeService.instance.popNewMedals();
    if (fresh.isEmpty || !mounted) return;
    VoiceService.instance.speak(
        'Chúc mừng! Bạn vừa nhận huy chương ${fresh.first.title}.');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('🎉 Huy chương mới!', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in fresh) ...[
              MedalIcon(medal: m, earned: true, size: 90),
              const SizedBox(height: 10),
              Text(m.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              Text(m.desc,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 16),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Tuyệt!', style: TextStyle(color: AppColors.lime)),
          ),
        ],
      ),
    );
  }

  /// Chọn kiểu ảnh chia sẻ: kèm ảnh chụp (kiểu Strava) hoặc thẻ bản đồ.
  void _chooseShare() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 8, bottom: 8),
                child: Text('Chia sẻ buổi chạy',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              ListTile(
                leading: Icon(Icons.add_a_photo_rounded, color: AppColors.lime),
                title: const Text('Ảnh chụp + số liệu',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Chụp ảnh hoặc chọn từ thư viện, vẽ km, pace, lộ trình lên ảnh',
                    style: TextStyle(color: AppColors.textSecondary)),
                onTap: () {
                  Navigator.pop(ctx);
                  _openPhotoShare();
                },
              ),
              ListTile(
                leading: Icon(Icons.map_rounded, color: AppColors.lime),
                title: const Text('Thẻ bản đồ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Bản đồ lộ trình kèm số liệu',
                    style: TextStyle(color: AppColors.textSecondary)),
                onTap: () {
                  Navigator.pop(ctx);
                  _shareRun();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPhotoShare() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PhotoShareScreen(run: widget.run)),
      );

  void _shareRun() {
    final run = widget.run;
    final positions = run.points.map((p) => p.position).toList();
    showShareImageSheet(
      context,
      title: 'Chia sẻ buổi chạy',
      fileName: 'runbeat_run_${run.id}.png',
      text: 'Mình vừa ${run.name.toLowerCase()} ${Fmt.km(run.distance)} km '
          'trong ${Fmt.duration(run.duration)} '
          '(pace ${Fmt.pace(run.avgPace)}/km) với RunBeat! 🏃',
      card: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          color: AppColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 210,
                child: IgnorePointer(
                  child: RunMap(
                    center: positions.isNotEmpty
                        ? positions.first
                        : const LatLng(10.7769, 106.7009),
                    fitPoints: positions,
                    polylines: _heatLines,
                    startMarker: positions.isNotEmpty ? positions.first : null,
                    marker: positions.isNotEmpty ? positions.last : null,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${run.name} · ${Fmt.date(run.startTime)}',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const AppLogo(size: 28),
                        const SizedBox(width: 6),
                        Text('RunBeat',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.lime)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _Stat(Fmt.km(run.distance), 'Km'),
                        _Stat(Fmt.duration(run.duration), 'Thời gian'),
                        _Stat(Fmt.pace(run.avgPace), 'Pace /km'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tô màu từng đoạn ngắn (4 điểm) theo tốc độ trung bình của đoạn đó.
  List<Polyline> _buildHeatLines() {
    final pts = widget.run.points;
    final speeds = _speeds;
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

  /// Pace (giây/km) nhanh nhất trên một đoạn liên tục dài ít nhất [window] mét.
  /// Dùng "hai con trỏ": với mỗi điểm cuối, tìm điểm đầu gần nhất sao cho
  /// đoạn giữa hai điểm vẫn ≥ [window].
  static double? _bestPaceOver(List<TrackPoint> pts, double window) {
    double? best;
    var j = 0;
    for (var i = 1; i < pts.length; i++) {
      while (j + 1 < i && pts[i].distance - pts[j + 1].distance >= window) {
        j++;
      }
      final dd = pts[i].distance - pts[j].distance;
      if (dd < window) continue;
      final dt = (pts[i].elapsed - pts[j].elapsed).inMilliseconds / 1000;
      if (dt <= 0) continue;
      final pace = dt / (dd / 1000);
      if (best == null || pace < best) best = pace;
    }
    return best;
  }

  /// Làm mượt tốc độ bằng trung bình 7 điểm xung quanh
  /// (bỏ các giá trị > 7 m/s — chắc chắn là GPS nhảy ở dữ liệu cũ).
  static List<double> _smoothedSpeeds(List<TrackPoint> pts) {
    return List.generate(pts.length, (i) {
      var sum = 0.0;
      var n = 0;
      for (var j = math.max(1, i - 3); j <= math.min(pts.length - 1, i + 3); j++) {
        if (pts[j].segment == pts[i].segment) {
          sum += math.min(pts[j].speed, 7.0);
          n++;
        }
      }
      return n == 0 ? 0.0 : sum / n;
    });
  }

  Future<void> _saveAsRoute() async {
    final result = await showSaveRouteSheet(
      context,
      initialName: widget.run.name,
    );
    if (result == null || !mounted) return;
    final route = SavedRoute.fromRun(widget.run, name: result.$1, type: result.$2);
    RouteStore.instance.add(route);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Đã lưu cung đường "${route.name}"'),
      action: SnackBarAction(
        label: 'Xem',
        textColor: AppColors.lime,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => RouteDetailScreen(routeId: route.id)),
        ),
      ),
    ));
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
                        const SizedBox(width: 10),
                        _CircleIcon(
                          icon: Icons.share_rounded,
                          onTap: _chooseShare,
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
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                if (run.intervals != null &&
                    run.intervals!.any((r) => r.kind == IntervalKind.work)) ...[
                  const SizedBox(height: 16),
                  _IntervalSummary(run: run),
                ],
                if (run.ghostDeltaSec != null) ...[
                  const SizedBox(height: 16),
                  _GhostResult(
                      delta: run.ghostDeltaSec!,
                      label: run.ghostLabel ?? 'lần trước'),
                ],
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
                            Fmt.pace(_bestPace ?? run.avgPace),
                            'Pace nhanh nhất',
                            small: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.lime,
                      side: BorderSide(color: AppColors.lime),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: _saveAsRoute,
                    icon: const Icon(Icons.bookmark_add_rounded),
                    label: const Text('Lưu thành cung đường',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.textOnLime,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: _openPhotoShare,
                    icon: const Icon(Icons.add_a_photo_rounded),
                    label: const Text('Thêm ảnh & chia sẻ',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 28),
                const Text('Pace theo km',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                _KmPaceBars(paces: run.kmPaces, range: _range),
                const SizedBox(height: 28),
                _HeartSection(run: run),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================================

/// Nhịp tim (giả lập), thời gian ở từng Zone, cadence, sải chân và gợi ý.
class _HeartSection extends StatelessWidget {
  const _HeartSection({required this.run});
  final RunSession run;

  /// Zone nên chạy nhiều nhất theo mục tiêu người dùng chọn.
  static (String, String) _advice(RunGoal goal) => switch (goal) {
        RunGoal.loseWeight =>
          ('Zone 2', 'Chạy chậm, đều và lâu ở Zone 2 giúp đốt mỡ hiệu quả.'),
        RunGoal.run5k => (
            'Zone 3–4',
            'Xen kẽ chạy Zone 2 với vài đoạn nhanh Zone 4 để cải thiện tốc độ 5K.'
          ),
        RunGoal.run10k => (
            'Zone 2–3',
            'Phần lớn ở Zone 2–3 để xây sức bền, thêm 1 buổi tempo Zone 4/tuần.'
          ),
        RunGoal.stayHealthy =>
          ('Zone 2', 'Duy trì Zone 2 khoảng 150 phút mỗi tuần là đủ cho sức khỏe.'),
      };

  @override
  Widget build(BuildContext context) {
    final hr = run.heartRates;
    final zoneSeconds = List<int>.filled(5, 0);
    for (final b in hr) {
      zoneSeconds[HeartZones.zoneOf(b) - 1] += RunSession.hrInterval;
    }
    final total = zoneSeconds.fold<int>(0, (a, b) => a + b);
    var topZone = 0;
    for (var i = 1; i < 5; i++) {
      if (zoneSeconds[i] > zoneSeconds[topZone]) topZone = i;
    }
    final (zoneAdvice, adviceText) = _advice(AppState.instance.goal);
    final stride = run.avgStride;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Nhịp tim',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            if (run.hrSimulated)
              Text('(giả lập)',
                  style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 12),
        if (hr.isEmpty)
          Text('Chưa có dữ liệu nhịp tim cho buổi chạy này.',
              style: TextStyle(color: AppColors.textSecondary))
        else ...[
          Row(
            children: [
              _SmallStat('${run.avgHr}', 'TB (bpm)'),
              _SmallStat('${run.maxHr}', 'Cao nhất'),
              _SmallStat(run.avgCadence == null ? '—' : '${run.avgCadence}',
                  'Cadence (spm)'),
              _SmallStat(
                  stride == null
                      ? '—'
                      : stride.toStringAsFixed(2).replaceAll('.', ','),
                  'Sải chân (m)'),
            ],
          ),
          const SizedBox(height: 16),
          for (var z = 4; z >= 0; z--)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text('Z${z + 1}',
                        style: TextStyle(
                            color: HeartZones.colors[z],
                            fontWeight: FontWeight.w800)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : zoneSeconds[z] / total,
                        minHeight: 14,
                        backgroundColor: AppColors.surfaceLight,
                        color: HeartZones.colors[z],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 62,
                    child: Text(
                      Fmt.duration(Duration(seconds: zoneSeconds[z])),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.lime.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.lime.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Buổi này bạn chạy nhiều nhất ở Zone ${topZone + 1} '
                  '(${HeartZones.names[topZone]}).',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Gợi ý cho mục tiêu "${AppState.instance.goal.label}": '
                  '$zoneAdvice. $adviceText',
                  style: TextStyle(
                      color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SmallStat extends StatelessWidget {
  const _SmallStat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 12)),
          ],
        ),
      );
}

/// Khoảng tốc độ (bỏ 5% thấp nhất & cao nhất để tránh nhiễu GPS).
class _SpeedRange {
  _SpeedRange(this.slow, this.fast);
  final double slow; // m/s
  final double fast; // m/s

  /// Thang màu theo phân vị 5%–95% của tốc độ đã làm mượt,
  /// để vài điểm bất thường không kéo giãn cả thang.
  factory _SpeedRange.from(List<double> speeds) {
    final s = speeds.where((v) => v > 0.5).toList()..sort();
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
      return Text(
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
                      style: TextStyle(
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
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  const Spacer(),
                  Text('${Fmt.pace(range.fastPace)} /km',
                      style: TextStyle(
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
                style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 13)),
          ],
        ),
      );
}

/// Kết quả đua với chính mình trên cung đường.
class _GhostResult extends StatelessWidget {
  const _GhostResult({required this.delta, required this.label});

  /// Dương = nhanh hơn bao nhiêu giây.
  final int delta;
  final String label;

  @override
  Widget build(BuildContext context) {
    final faster = delta > 0;
    final color = delta == 0
        ? AppColors.zone2
        : (faster ? AppColors.lime : AppColors.coral);
    final t = Fmt.duration(Duration(seconds: delta.abs()));
    final title = delta == 0
        ? 'Bằng đúng $label!'
        : faster
            ? 'Nhanh hơn $label $t'
            : 'Chậm hơn $label $t';
    final sub = faster
        ? (label == 'kỷ lục' ? 'Kỷ lục mới trên cung đường này! 🏆' : 'Bạn đã vượt qua chính mình 💪')
        : 'Lần sau bám sát bóng ma hơn nhé!';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          const Text('👻', style: TextStyle(fontSize: 30)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: color)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bảng pace từng lần chạy nhanh của bài biến tốc.
class _IntervalSummary extends StatelessWidget {
  const _IntervalSummary({required this.run});
  final RunSession run;

  @override
  Widget build(BuildContext context) {
    final work = run.intervals!
        .where((r) => r.kind == IntervalKind.work && r.pace != null)
        .toList();
    if (work.isEmpty) return const SizedBox.shrink();
    final paces = work.map((r) => r.pace!).toList();
    final best = paces.reduce(math.min);
    final worst = paces.reduce(math.max);
    final bestRep = work[paces.indexOf(best)].rep;
    final spread = (worst - best).round();

    final String comment;
    if (work.length >= 3 && paces.last - paces.first > 15) {
      comment = 'Các lần cuối chậm dần — lần sau hãy bắt đầu chậm hơn một chút.';
    } else if (spread <= 15) {
      comment = 'Giữ tốc độ rất đều giữa các lần. Tuyệt vời! 💪';
    } else {
      comment = 'Tốc độ còn dao động — cố giữ đều pace ở mọi lần.';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.coral.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, color: AppColors.coral),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Biến tốc · ${run.intervalName ?? ''}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final r in work)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text('Lần ${r.rep}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        // thanh dài hơn = nhanh hơn
                        value: worst == best
                            ? 1.0
                            : 0.35 + 0.65 * (worst - r.pace!) / (worst - best),
                        minHeight: 10,
                        backgroundColor: AppColors.surfaceLight,
                        valueColor: AlwaysStoppedAnimation(
                            r.pace == best ? AppColors.lime : AppColors.coral),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 96,
                    child: Text(
                      '${r.pace == best ? '⚡ ' : ''}${Fmt.pace(r.pace)} /km',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'Nhanh nhất: lần $bestRep · chênh lệch nhanh – chậm ${spread}s/km',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(comment, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
