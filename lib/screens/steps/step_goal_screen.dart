import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../services/step_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/progress_ring.dart';
import '../../widgets/text_input_dialog.dart';

/// Màn "Mục tiêu hôm nay": vòng tiến độ, chọn mục tiêu, 7 ngày trong tuần.
class StepGoalScreen extends StatelessWidget {
  const StepGoalScreen({super.key});

  static const _presets = [6000, 8000, 10000, 12000];
  static const _weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  Future<void> _editGoal(BuildContext context) async {
    final text = await showTextInputDialog(
      context,
      title: 'Mục tiêu bước mỗi ngày',
      initialText: AppState.instance.dailyStepGoal.toString(),
      hint: 'Ví dụ 9000',
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    );
    final value = text == null ? null : int.tryParse(text);
    if (value != null && value >= 1000 && value <= 50000) {
      AppState.instance.setDailyStepGoal(value);
    } else if (value != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Mục tiêu cần từ 1.000 đến 50.000 bước.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mục tiêu hôm nay',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton(
            onPressed: () => _editGoal(context),
            child: const Text('Sửa',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([StepService.instance, AppState.instance]),
        builder: (context, _) {
          final s = StepService.instance;
          final app = AppState.instance;
          final goal = app.dailyStepGoal;
          final today = s.today;
          final progress = today / goal;
          final remaining = (goal - today).clamp(0, goal);
          final week = s.thisWeek();
          final todayIndex = DateTime.now().weekday - 1;
          final reached = [
            for (var i = 0; i <= todayIndex; i++)
              if (week[i] >= goal) i,
          ].length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              Center(
                child: ProgressRing(
                  progress: progress,
                  size: 260,
                  strokeWidth: 26,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(Fmt.thousands(today),
                          style: const TextStyle(
                              fontSize: 48, fontWeight: FontWeight.w800)),
                      Text(
                        '/ ${Fmt.thousands(goal)} bước · ${(progress * 100).round()}%',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Chọn nhanh mục tiêu
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    for (final p in _presets)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => app.setDailyStepGoal(p),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: goal == p
                                  ? AppColors.lime
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              Fmt.thousands(p),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: goal == p
                                    ? AppColors.textOnLime
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Còn lại',
                      value: remaining == 0
                          ? 'Đạt rồi! 🎉'
                          : Fmt.thousands(remaining),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _Stat(
                      label: 'Ước tính',
                      value: Fmt.km(remaining * app.strideMeters, decimals: 1),
                      unit: 'km',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Tuần này
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Tuần này',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        Text(
                          '$reached/${todayIndex + 1} đạt mục tiêu',
                          style: const TextStyle(
                              color: AppColors.lime,
                              fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 7; i++)
                          Column(
                            children: [
                              Opacity(
                                opacity: i > todayIndex ? 0.3 : 1,
                                child: ProgressRing(
                                  progress: i > todayIndex ? 0 : week[i] / goal,
                                  size: 36,
                                  strokeWidth: 5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _weekdayShort[i],
                                style: TextStyle(
                                  fontSize: 12,
                                  color: i == todayIndex
                                      ? AppColors.lime
                                      : AppColors.textSecondary,
                                  fontWeight: i == todayIndex
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                      ],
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

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.unit});
  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(value,
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800)),
                  ),
                ),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Text(unit!,
                      style: const TextStyle(color: AppColors.textSecondary)),
                ],
              ],
            ),
          ],
        ),
      );
}
