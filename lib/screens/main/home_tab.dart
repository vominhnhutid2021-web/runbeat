import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/run_history.dart';
import '../../services/step_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/progress_ring.dart';
import '../steps/steps_screen.dart';

/// Trang chủ: tổng quan hôm nay.
/// Bước chân và km tháng là dữ liệu thật; điểm Sẵn sàng còn là số mẫu
/// (sẽ tính từ giấc ngủ + nhịp tim nghỉ khi nối Health Connect).
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onStartRun});

  final VoidCallback onStartRun;

  static const _mockReadiness = 78;

  String _weekday(DateTime d) {
    const names = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];
    return '${names[d.weekday - 1]}, ${d.day}/${d.month}';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;

    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge(
            [state, StepService.instance, RunHistory.instance]),
        builder: (context, _) {
          final goal = state.dailyStepGoal;
          final steps = StepService.instance.today;
          final progress = steps / goal;
          final name = (state.name?.isNotEmpty ?? false)
              ? state.name!.split(' ').last
              : 'bạn';

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Chào $name 👋',
                            style: const TextStyle(
                                fontSize: 26, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(_weekday(DateTime.now()),
                            style: const TextStyle(
                                color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  _Chip(text: 'Mục tiêu: ${state.goal.label}'),
                ],
              ),
              const SizedBox(height: 24),

              // Vòng tiến độ bước chân — chạm để xem chi tiết
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const StepsScreen()),
                ),
                child: _Card(
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text('Bước chân hôm nay',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w700)),
                        ),
                        Text('Chi tiết',
                            style: TextStyle(color: AppColors.textSecondary)),
                        Icon(Icons.chevron_right_rounded,
                            color: AppColors.textSecondary),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ProgressRing(
                      progress: progress,
                      size: 200,
                      strokeWidth: 18,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(Fmt.thousands(steps),
                              style: const TextStyle(
                                  fontSize: 40, fontWeight: FontWeight.w800)),
                          Text(
                            '/ ${Fmt.thousands(goal)} · ${(progress * 100).round()}%',
                            style: const TextStyle(
                                color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              ),
              const SizedBox(height: 16),

              // Hai ô nhỏ: sẵn sàng + quãng đường
              Row(
                children: [
                  const Expanded(
                    child: _StatTile(
                      label: 'Sẵn sàng',
                      value: '$_mockReadiness',
                      unit: '/100',
                      highlight: true,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _StatTile(
                      label: 'Chạy tháng này',
                      value: Fmt.km(RunHistory.instance.distanceThisMonth,
                          decimals: 1),
                      unit: 'km',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Khá tốt. Nên chạy nhẹ ở Zone 2. (điểm mẫu)',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 28),
              PrimaryButton(
                label: 'Bắt đầu chạy',
                uppercase: true,
                onPressed: onStartRun,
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
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.unit,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String unit;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return _Card(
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
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: highlight ? AppColors.lime : AppColors.textPrimary,
                  )),
              const SizedBox(width: 4),
              Text(unit,
                  style: const TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.lime.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.lime,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );
}
