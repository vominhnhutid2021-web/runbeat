import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../services/health_log.dart';
import '../../services/heart_rate.dart';
import '../../services/run_history.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/bar_chart.dart';
import '../../widgets/mini_line_chart.dart';
import '../../widgets/progress_ring.dart';
import '../../widgets/text_input_dialog.dart';

/// Màn Sức khỏe: điểm Sẵn sàng, nhật ký hôm nay, biểu đồ, vùng nhịp tim.
class HealthScreen extends StatelessWidget {
  const HealthScreen({super.key});

  static const _weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  /// Hỏi một con số. Trả về null nếu bỏ qua hoặc nhập sai.
  static Future<double?> _askNumber(
    BuildContext context, {
    required String title,
    required String hint,
    required double min,
    required double max,
    String? initial,
    bool decimal = true,
  }) async {
    final text = await showTextInputDialog(
      context,
      title: title,
      hint: hint,
      initialText: initial ?? '',
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]')),
      ],
    );
    if (text == null || text.isEmpty) return null;
    final v = double.tryParse(text.replaceAll(',', '.'));
    if (v == null || v < min || v > max) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Giá trị cần trong khoảng ${_num(min)}–${_num(max)}.'),
        ));
      }
      return null;
    }
    return v;
  }

  static String _num(double v) =>
      (v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1))
          .replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final log = HealthLog.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sức khỏe',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          PopupMenuButton<String>(
            color: AppColors.surface,
            onSelected: (v) {
              if (v == 'sample') log.generateSampleData();
              if (v == 'clear') log.clear();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'sample', child: Text('Tạo dữ liệu mẫu')),
              PopupMenuItem(value: 'clear', child: Text('Xóa nhật ký')),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge(
            [log, AppState.instance, RunHistory.instance]),
        builder: (context, _) {
          final today = log.today;
          final r = log.readiness();
          final app = AppState.instance;
          final weight = today.weightKg ?? log.latestWeight ?? app.weightKg;
          final bmi = HealthLog.bmiOf(weight, app.heightCm);
          final days7 = log.lastDays(7);
          final days30 = log.lastDays(30);

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              // ---------- Điểm Sẵn sàng ----------
              _Card(
                child: Column(
                  children: [
                    Row(
                      children: [
                        ProgressRing(
                          progress: r.score / 100,
                          size: 110,
                          strokeWidth: 12,
                          child: Text(r.hasData ? '${r.score}' : '—',
                              style: const TextStyle(
                                  fontSize: 34, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Sẵn sàng hôm nay',
                                  style: TextStyle(
                                      color: AppColors.textSecondary)),
                              const SizedBox(height: 4),
                              Text(
                                r.hasData ? r.label : 'Chưa đủ dữ liệu',
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.lime),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                r.hasData
                                    ? r.advice
                                    : 'Nhập giấc ngủ đêm qua và nhịp tim nghỉ '
                                        'sáng nay để tính điểm.',
                                style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    height: 1.35),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _Factor(
                          label: 'Giấc ngủ',
                          value: r.sleepHours == null
                              ? '—'
                              : '${_num(r.sleepHours!)} giờ',
                          score: r.sleepScore,
                        ),
                        _Factor(
                          label: 'Nhịp tim nghỉ',
                          value: r.restingHr == null
                              ? '—'
                              : '${r.restingHr} bpm',
                          sub: r.baselineHr == null
                              ? null
                              : 'TB 7 ngày ${r.baselineHr}',
                          score: r.hrScore,
                        ),
                        _Factor(
                          label: 'Chạy 48 giờ',
                          value: '${Fmt.km(r.recentKm * 1000, decimals: 1)} km',
                          score: r.loadScore,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Thông tin chỉ để tham khảo, không phải chẩn đoán y tế.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 24),

              // ---------- Nhật ký hôm nay ----------
              const Text('Nhật ký hôm nay',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _LogTile(
                      icon: Icons.monitor_weight_rounded,
                      label: 'Cân nặng',
                      value: weight == null ? '—' : _num(weight),
                      unit: 'kg',
                      sub: bmi == null
                          ? 'Nhập chiều cao ở Hồ sơ để tính BMI'
                          : 'BMI ${_num(double.parse(bmi.$1.toStringAsFixed(1)))} · ${bmi.$2}',
                      onTap: () async {
                        final v = await _askNumber(context,
                            title: 'Cân nặng hôm nay (kg)',
                            hint: 'Ví dụ 62,5',
                            min: 25,
                            max: 250,
                            initial: weight == null ? null : _num(weight));
                        if (v != null) log.setWeight(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _LogTile(
                      icon: Icons.bedtime_rounded,
                      label: 'Giấc ngủ đêm qua',
                      value: today.sleepHours == null
                          ? '—'
                          : _num(today.sleepHours!),
                      unit: 'giờ',
                      sub: 'Nên ngủ 7–9 giờ',
                      onTap: () async {
                        final v = await _askNumber(context,
                            title: 'Đêm qua bạn ngủ mấy giờ?',
                            hint: 'Ví dụ 7,5',
                            min: 0,
                            max: 16);
                        if (v != null) log.setSleep(v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _LogTile(
                      icon: Icons.favorite_rounded,
                      label: 'Nhịp tim nghỉ',
                      value: today.restingHr == null
                          ? '—'
                          : '${today.restingHr}',
                      unit: 'bpm',
                      sub: 'Đo lúc vừa ngủ dậy',
                      onTap: () async {
                        final v = await _askNumber(context,
                            title: 'Nhịp tim nghỉ sáng nay (bpm)',
                            hint: 'Ví dụ 60',
                            min: 30,
                            max: 120,
                            decimal: false);
                        if (v != null) log.setRestingHr(v.round());
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _WaterTile(
                      ml: today.waterMl,
                      goal: log.waterGoalMl,
                      onAdd: () => log.addWater(250),
                      onRemove: () => log.addWater(-250),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ---------- Biểu đồ ----------
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Giấc ngủ 7 ngày (giờ)',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    SimpleBarChart(
                      height: 110,
                      // tính theo phút để biểu đồ cột dùng số nguyên
                      values: [
                        for (final (_, e) in days7)
                          ((e.sleepHours ?? 0) * 60).round(),
                      ],
                      goalLine: 7 * 60,
                      highlight: 6,
                      color: const Color(0xFF8B5CF6),
                      labelFor: (i) =>
                          _weekdayShort[days7[i].$1.weekday - 1],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cân nặng 30 ngày (kg)',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    MiniLineChart(
                      values: [for (final (_, e) in days30) e.weightKg],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ---------- Vùng nhịp tim ----------
              const Text('Vùng nhịp tim của bạn',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'Nhịp tối đa ước tính ${HeartZones.maxHr} bpm '
                '(220 − tuổi${app.age == null ? ', chưa nhập ngày sinh' : ''})',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              for (var z = 5; z >= 1; z--)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: HeartZones.colorOf(z).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Text('Zone $z',
                          style: TextStyle(
                              color: HeartZones.colorOf(z),
                              fontWeight: FontWeight.w800)),
                      const SizedBox(width: 12),
                      Text(HeartZones.names[z - 1]),
                      const Spacer(),
                      Text('${HeartZones.rangeText(z)} bpm',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.sync_rounded, color: AppColors.textSecondary),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Đồng bộ Health Connect (nhịp tim, giấc ngủ, cân nặng từ '
                        'đồng hồ/điện thoại) sẽ có ở bước tiếp theo.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );
}

class _Factor extends StatelessWidget {
  const _Factor({
    required this.label,
    required this.value,
    this.sub,
    this.score,
  });
  final String label;
  final String value;
  final String? sub;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final color = score == null
        ? AppColors.textSecondary
        : (score! >= 75
            ? AppColors.lime
            : (score! >= 50 ? AppColors.zone4 : AppColors.coral));
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(fontWeight: FontWeight.w800, color: color)),
          if (sub != null)
            Text(sub!,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 11)),
        ],
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.sub,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: AppColors.lime),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 13)),
                    ),
                    const Icon(Icons.edit_rounded,
                        size: 14, color: AppColors.textSecondary),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(value,
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(unit,
                          style:
                              const TextStyle(color: AppColors.textSecondary)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(sub,
                    maxLines: 2,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ),
      );
}

class _WaterTile extends StatelessWidget {
  const _WaterTile({
    required this.ml,
    required this.goal,
    required this.onAdd,
    required this.onRemove,
  });
  final int ml;
  final int goal;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.water_drop_rounded,
                    size: 18, color: Color(0xFF38BDF8)),
                SizedBox(width: 6),
                Text('Nước uống',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 10),
            Text('${Fmt.thousands(ml)} ml',
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: goal == 0 ? 0 : (ml / goal).clamp(0.0, 1.0).toDouble(),
                minHeight: 6,
                backgroundColor: AppColors.surfaceLight,
                color: const Color(0xFF38BDF8),
              ),
            ),
            const SizedBox(height: 4),
            Text('Mục tiêu ${Fmt.thousands(goal)} ml',
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: ml > 0 ? onRemove : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF38BDF8),
                    foregroundColor: AppColors.textOnLime,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onAdd,
                  child: const Text('+250 ml',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      );
}
