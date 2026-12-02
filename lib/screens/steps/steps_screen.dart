import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/permission_service.dart';
import '../../services/step_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/bar_chart.dart';
import 'step_goal_screen.dart';

enum _Range { hour, day, week }

/// Màn "Bước chân": biểu đồ theo Giờ / Ngày / Tuần.
class StepsScreen extends StatefulWidget {
  const StepsScreen({super.key});

  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> {
  _Range _range = _Range.hour;

  static const _weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static const _weekdayFull = [
    'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bước chân',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StepGoalScreen()),
            ),
            icon: const Icon(Icons.flag_rounded, color: AppColors.lime),
            label: const Text('Mục tiêu',
                style: TextStyle(color: AppColors.lime)),
          ),
          PopupMenuButton<String>(
            color: AppColors.surface,
            onSelected: (v) {
              if (v == 'sample') StepService.instance.generateSampleData();
              if (v == 'clear') StepService.instance.clearData();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'sample', child: Text('Tạo dữ liệu mẫu')),
              PopupMenuItem(value: 'clear', child: Text('Xóa dữ liệu bước')),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([StepService.instance, AppState.instance]),
        builder: (context, _) {
          final s = StepService.instance;
          final stride = AppState.instance.strideMeters;

          // ---- Chuẩn bị dữ liệu theo chế độ xem ----
          late List<int> values;
          late String Function(int) label;
          late String heading;
          late int bigNumber;
          late String sub;
          int? dimFrom;
          int? highlight;
          late String bestTitle;
          late String bestValue;
          late String bestSub;
          late int totalForStats;
          late int activeUnits;
          late String activeLabel;

          switch (_range) {
            case _Range.hour:
              values = s.hoursOf(now);
              label = (i) => i % 6 == 0 ? '${i}h' : '';
              heading = 'Hôm nay';
              bigNumber = s.today;
              sub = s.lastUpdate == null
                  ? 'Chưa có cập nhật từ cảm biến'
                  : 'Cập nhật ${Fmt.time(s.lastUpdate!)}';
              dimFrom = now.hour + 1;
              final best = _argMax(values);
              bestTitle = 'Giờ nhiều bước nhất';
              bestValue = '${best}h – ${best + 1}h';
              bestSub = '${Fmt.thousands(values[best])} bước trong khung giờ này';
              totalForStats = s.today;
              activeUnits = values.where((v) => v >= 250).length;
              activeLabel = 'Giờ hoạt động';
            case _Range.day:
              values = s.lastDays(7);
              label = (i) {
                final d = DateTime(now.year, now.month, now.day - (6 - i));
                return _weekdayShort[d.weekday - 1];
              };
              final total = values.fold<int>(0, (a, b) => a + b);
              heading = '7 ngày qua';
              bigNumber = total;
              sub = 'Trung bình ${Fmt.thousands((total / 7).round())} bước/ngày';
              highlight = 6;
              final best = _argMax(values);
              final bestDay = DateTime(now.year, now.month, now.day - (6 - best));
              bestTitle = 'Ngày nhiều bước nhất';
              bestValue = _weekdayFull[bestDay.weekday - 1];
              bestSub = '${Fmt.thousands(values[best])} bước · ${Fmt.date(bestDay)}';
              totalForStats = total;
              activeUnits = values
                  .where((v) => v >= AppState.instance.dailyStepGoal)
                  .length;
              activeLabel = 'Ngày đạt mục tiêu';
            case _Range.week:
              values = s.lastWeeks(8);
              label = (i) => i == 7 ? 'Tuần này' : (i % 2 == 1 ? '-${7 - i}' : '');
              final total = values.fold<int>(0, (a, b) => a + b);
              heading = '8 tuần qua';
              bigNumber = total;
              sub = 'Trung bình ${Fmt.thousands((total / 8).round())} bước/tuần';
              highlight = 7;
              final best = _argMax(values);
              bestTitle = 'Tuần nhiều bước nhất';
              bestValue = best == 7 ? 'Tuần này' : '${7 - best} tuần trước';
              bestSub = '${Fmt.thousands(values[best])} bước';
              totalForStats = total;
              activeUnits = values
                  .where((v) => v >= AppState.instance.dailyStepGoal * 7)
                  .length;
              activeLabel = 'Tuần đạt mục tiêu';
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              Text(
                '${_weekdayFull[now.weekday - 1]}, ${Fmt.date(now)}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              if (!s.sensorActive && s.sensorError != null) ...[
                _SensorBanner(message: s.sensorError!),
                const SizedBox(height: 16),
              ],
              _Segmented(
                value: _range,
                onChanged: (r) => setState(() => _range = r),
              ),
              const SizedBox(height: 16),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(heading,
                        style:
                            const TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(Fmt.thousands(bigNumber),
                            style: const TextStyle(
                                fontSize: 44, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 6),
                        const Text('bước',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ],
                    ),
                    Text(sub,
                        style:
                            const TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 24),
                    SimpleBarChart(
                      values: values,
                      labelFor: label,
                      dimFrom: dimFrom,
                      highlight: highlight,
                      goalLine: _range == _Range.day
                          ? AppState.instance.dailyStepGoal
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: 'Quãng đường',
                      value: Fmt.km(totalForStats * stride, decimals: 1),
                      unit: 'km',
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _MiniStat(
                      label: activeLabel,
                      value: '$activeUnits',
                      unit: _range == _Range.hour ? 'giờ' : '/${values.length}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(bestTitle,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        Text(
                          values.every((v) => v == 0) ? '—' : bestValue,
                          style: const TextStyle(
                              color: AppColors.lime,
                              fontSize: 16,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      values.every((v) => v == 0)
                          ? 'Chưa có dữ liệu'
                          : bestSub,
                      style: const TextStyle(color: AppColors.textSecondary),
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

  static int _argMax(List<int> v) {
    var best = 0;
    for (var i = 1; i < v.length; i++) {
      if (v[i] > v[best]) best = i;
    }
    return best;
  }
}

class _SensorBanner extends StatelessWidget {
  const _SensorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final needPermission = message.contains('quyền');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.zone4.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.zone4.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.zone4),
              const SizedBox(width: 10),
              Expanded(
                child: Text(message,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            needPermission
                ? 'Cấp quyền để RunBeat đếm bước cả ngày.'
                : 'Máy ảo không có cảm biến bước. Bạn có thể tạo dữ liệu mẫu để xem thử.',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () async {
                if (needPermission) {
                  final ok =
                      await PermissionService.requestByKey(context, 'activity');
                  AppState.instance.setPermission('activity', ok);
                  if (ok) StepService.instance.start();
                } else {
                  StepService.instance.generateSampleData();
                }
              },
              child: Text(
                needPermission ? 'Cấp quyền' : 'Tạo dữ liệu mẫu',
                style: const TextStyle(
                    color: AppColors.lime, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.onChanged});
  final _Range value;
  final ValueChanged<_Range> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = {_Range.hour: 'Giờ', _Range.day: 'Ngày', _Range.week: 'Tuần'};
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final r in _Range.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: r == value ? AppColors.lime : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    labels[r]!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: r == value
                          ? AppColors.textOnLime
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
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
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.unit});
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) => _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value,
                    style: const TextStyle(
                        fontSize: 30, fontWeight: FontWeight.w800)),
                const SizedBox(width: 4),
                Text(unit,
                    style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ],
        ),
      );
}
