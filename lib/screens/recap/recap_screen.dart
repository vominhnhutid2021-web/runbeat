import 'package:flutter/material.dart';

import '../../services/recap_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/bar_chart.dart';
import '../../widgets/share_image_sheet.dart';
import '../challenges/challenges_tab.dart' show MedalIcon;
import '../onboarding/welcome_screen.dart' show AppLogo;

const _weekdays = [
  '',
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ nhật',
];

/// "12 giờ 05 phút" hoặc "45 phút"
String _hoursText(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h == 0) return '$m phút';
  return '$h giờ ${m.toString().padLeft(2, '0')} phút';
}

/// Giờ 6 → "6h – 7h sáng"
String _hourText(int h) {
  final part = h < 11
      ? 'sáng'
      : h < 14
          ? 'trưa'
          : h < 18
              ? 'chiều'
              : 'tối';
  return '${h}h – ${h + 1}h $part';
}

/// Tổng kết tháng / năm kiểu "Wrapped": tổng km, kỷ lục, thói quen,
/// huy chương — và xuất ra ảnh để chia sẻ.
class RecapScreen extends StatefulWidget {
  const RecapScreen({super.key, this.yearly = false});

  /// Mở sẵn chế độ tổng kết năm.
  final bool yearly;

  @override
  State<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends State<RecapScreen> {
  late RecapPeriod _period;

  @override
  void initState() {
    super.initState();
    _period = widget.yearly ? RecapPeriod.thisYear() : RecapPeriod.thisMonth();
  }

  void _setYearly(bool yearly) {
    if (yearly == _period.isYear) return;
    final now = DateTime.now();
    setState(() {
      _period = yearly
          ? RecapPeriod.year(_period.year)
          : (_period.year == now.year
              ? RecapPeriod.month(now.year, now.month)
              : RecapPeriod.month(_period.year, 12));
    });
  }

  void _share(Recap r) {
    final p = r.persona;
    showShareImageSheet(
      context,
      title: 'Chia sẻ tổng kết',
      fileName: 'runbeat_tongket_${r.period.isYear ? r.period.year : '${r.period.year}_${r.period.month}'}.png',
      text: '${r.period.label} mình đã chạy ${Fmt.km(r.totalMeters, decimals: 1)} km '
          'trong ${r.runs.length} buổi với RunBeat — danh hiệu "${p.title}"! 🏃',
      card: _RecapShareCard(recap: r),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = Recap.compute(_period);
    final canNext = !_period.next.isFuture;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tổng kết',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (!r.isEmpty)
            IconButton(
              tooltip: 'Chia sẻ ảnh',
              onPressed: () => _share(r),
              icon: Icon(Icons.ios_share_rounded, color: AppColors.lime),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          // ---- Chọn kỳ ----
          Row(
            children: [
              Expanded(
                child: _Segment(
                  label: 'Tháng',
                  selected: !_period.isYear,
                  onTap: () => _setYearly(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Segment(
                  label: 'Năm',
                  selected: _period.isYear,
                  onTap: () => _setYearly(true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _period = _period.previous),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(_period.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                onPressed: canNext
                    ? () => setState(() => _period = _period.next)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),

          _HeroCard(recap: r),
          const SizedBox(height: 14),
          _PersonaCard(recap: r),

          if (r.isEmpty) ...[
            const SizedBox(height: 14),
            _Card(
              child: Column(
                children: [
                  Icon(Icons.directions_run_rounded,
                      size: 40, color: AppColors.textSecondary),
                  const SizedBox(height: 8),
                  Text(
                    'Chưa có buổi chạy nào trong ${_period.label.toLowerCase()}.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ] else ...[
            const _SectionTitle('Kỷ lục'),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.straighten_rounded,
                    label: 'Dài nhất',
                    value: '${Fmt.km(r.longestRun!.distance)} km',
                    sub: Fmt.date(r.longestRun!.startTime),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.speed_rounded,
                    label: 'Pace tốt nhất',
                    value: r.fastestRun == null
                        ? '--:--'
                        : '${Fmt.pace(r.fastestRun!.avgPace)} /km',
                    sub: r.fastestRun == null
                        ? 'Cần buổi ≥ 1 km'
                        : Fmt.date(r.fastestRun!.startTime),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.bolt_rounded,
                    label: 'Km nhanh nhất',
                    value: r.bestKmSeconds == null
                        ? '--:--'
                        : Fmt.pace(r.bestKmSeconds!.toDouble()),
                    sub: r.bestKmSeconds == null ? 'Chưa có' : 'phút:giây',
                  ),
                ),
              ],
            ),
            const _SectionTitle('Thói quen'),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.schedule_rounded,
                    label: 'Giờ hay chạy',
                    value: _hourText(r.favoriteHour!),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.event_rounded,
                    label: 'Ngày hay chạy',
                    value: _weekdays[r.favoriteWeekday!],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.local_fire_department_rounded,
                    label: 'Chuỗi dài nhất',
                    value: '${r.longestStreak} ngày',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.calendar_today_rounded,
                    label: 'Ngày có chạy',
                    value: '${r.activeDays} ngày',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _TimeOfDayCard(recap: r),
            _SectionTitle(_period.isYear ? 'Km theo tháng' : 'Km theo ngày'),
            _Card(
              child: SimpleBarChart(
                height: 130,
                values: [for (final m in r.buckets) (m / 100).round()],
                labelFor: (i) {
                  if (_period.isYear) return 'T${i + 1}';
                  final d = i + 1;
                  return (d == 1 || d % 5 == 0) ? '$d' : null;
                },
              ),
            ),
          ],

          const _SectionTitle('Bước chân'),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.directions_walk_rounded,
                  label: 'Tổng bước',
                  value: Fmt.thousands(r.totalSteps),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  icon: Icons.emoji_events_rounded,
                  label: 'Ngày nhiều nhất',
                  value: Fmt.thousands(r.bestStepDay),
                  sub: r.bestStepDate == null ? null : Fmt.date(r.bestStepDate!),
                ),
              ),
            ],
          ),

          if (r.medals.isNotEmpty) ...[
            _SectionTitle('Huy chương mới (${r.medals.length})'),
            _Card(
              child: Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final m in r.medals)
                    SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          MedalIcon(medal: m.def, earned: true, size: 56),
                          const SizedBox(height: 6),
                          Text(m.def.title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],

          if (!r.isEmpty) ...[
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Chia sẻ ảnh tổng kết',
              onPressed: () => _share(r),
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------
// Thành phần giao diện
// ------------------------------------------------------------------

class _Segment extends StatelessWidget {
  const _Segment(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : AppColors.surface,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
                color: selected ? AppColors.lime : AppColors.border),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.textOnLime : AppColors.textPrimary,
              )),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
  });
  final IconData icon;
  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.lime),
            const SizedBox(height: 8),
            Text(label,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(value,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (sub != null)
              Text(sub!,
                  style:
                      TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.recap});
  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final r = recap;
    final change = r.changeVsPrevious;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.lime.withValues(alpha: 0.28),
            AppColors.surface,
          ],
        ),
        border: Border.all(color: AppColors.lime.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tổng quãng đường',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(Fmt.km(r.totalMeters, decimals: 1),
                  style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w900,
                      height: 1.05)),
              const SizedBox(width: 6),
              Text('km',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lime)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _Mini(Icons.directions_run_rounded, '${r.runs.length} buổi'),
              _Mini(Icons.timer_outlined, _hoursText(r.totalTime)),
              _Mini(Icons.local_fire_department_outlined,
                  '${Fmt.thousands(r.totalCalories)} kcal'),
              if (r.avgPace != null)
                _Mini(Icons.speed_rounded, '${Fmt.pace(r.avgPace)} /km TB'),
            ],
          ),
          if (change != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: (change >= 0 ? AppColors.lime : AppColors.coral)
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${change >= 0 ? '▲' : '▼'} ${change.abs().toStringAsFixed(0)}% '
                'so với ${r.period.unitWord} trước',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: change >= 0 ? AppColors.lime : AppColors.coral,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      );
}

class _PersonaCard extends StatelessWidget {
  const _PersonaCard({required this.recap});
  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final p = recap.persona;
    return _Card(
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.lime.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.workspace_premium_rounded,
                color: AppColors.lime, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Danh hiệu của bạn',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
                Text(p.title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(p.desc, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 6),
                Text(recap.funFact,
                    style: TextStyle(
                        fontSize: 13,
                        color: AppColors.lime,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeOfDayCard extends StatelessWidget {
  const _TimeOfDayCard({required this.recap});
  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final total = recap.runs.length;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Buổi trong ngày',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final e in recap.timeOfDay.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Text(e.key,
                        style: TextStyle(color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : e.value / total,
                        minHeight: 10,
                        backgroundColor: AppColors.surfaceLight,
                        valueColor: AlwaysStoppedAnimation(AppColors.lime),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text('${e.value}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------
// Ảnh chia sẻ — luôn dùng màu thương hiệu (nền tối, xanh chanh) để ảnh
// đăng lên mạng xã hội trông giống nhau dù app đang ở theme nào.
// ------------------------------------------------------------------

class _RecapShareCard extends StatelessWidget {
  const _RecapShareCard({required this.recap});
  final Recap recap;

  static const _bg = AppColors.brandDark;
  static const _lime = AppColors.brandLime;
  static const _text = Color(0xFFF5F7FA);
  static const _muted = Color(0xFF9AA3B2);
  static const _tile = Color(0xFF1B1F27);

  @override
  Widget build(BuildContext context) {
    final r = recap;
    final p = r.persona;
    final maxB = r.buckets.fold<double>(0, (a, b) => b > a ? b : a);

    Widget stat(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(color: _muted, fontSize: 11)),
                const SizedBox(height: 2),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        color: _bg,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AppLogo(size: 30),
                const SizedBox(width: 10),
                const Text('RunBeat',
                    style: TextStyle(
                        color: _text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                const Spacer(),
                Text('TỔNG KẾT ${r.period.label.toUpperCase()}',
                    style: const TextStyle(
                        color: _lime,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8)),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(Fmt.km(r.totalMeters, decimals: 1),
                    style: const TextStyle(
                        color: _text,
                        fontSize: 60,
                        fontWeight: FontWeight.w900,
                        height: 1)),
                const SizedBox(width: 6),
                const Text('km',
                    style: TextStyle(
                        color: _lime,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            Text(r.funFact,
                style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 14),
            // biểu đồ cột mini
            SizedBox(
              height: 46,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final b in r.buckets)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.2),
                        child: Container(
                          height: maxB <= 0 ? 3 : 3 + 43 * b / maxB,
                          decoration: BoxDecoration(
                            color: b > 0 ? _lime : _tile,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              stat('Buổi chạy', '${r.runs.length}'),
              const SizedBox(width: 8),
              stat('Thời gian', _hoursText(r.totalTime)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              stat('Dài nhất',
                  r.longestRun == null ? '—' : '${Fmt.km(r.longestRun!.distance)} km'),
              const SizedBox(width: 8),
              stat('Pace tốt nhất',
                  r.fastestRun == null ? '--:--' : '${Fmt.pace(r.fastestRun!.avgPace)} /km'),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              stat('Hay chạy lúc',
                  r.favoriteHour == null ? '—' : _hourText(r.favoriteHour!)),
              const SizedBox(width: 8),
              stat('Chuỗi dài nhất', '${r.longestStreak} ngày'),
            ]),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _lime,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium_rounded,
                      color: _bg, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.title,
                            style: const TextStyle(
                                color: _bg,
                                fontSize: 16,
                                fontWeight: FontWeight.w900)),
                        Text(p.desc,
                            style: const TextStyle(color: _bg, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
