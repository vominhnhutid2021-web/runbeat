import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/health_log.dart';
import '../../services/run_history.dart';
import '../../services/step_service.dart';
import '../../services/training_plan.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/avatar_picker.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/progress_ring.dart';
import '../health/health_screen.dart';
import '../plan/plan_screen.dart';
import '../recap/recap_screen.dart';
import '../steps/steps_screen.dart';

/// Trang chủ: tổng quan hôm nay.
/// Điểm Sẵn sàng tính từ nhật ký sức khỏe (giấc ngủ, nhịp tim nghỉ, tải chạy).
class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onStartRun});

  final VoidCallback onStartRun;


  String _weekday(DateTime d) {
    const names = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];
    return '${names[d.weekday - 1]}, ${d.day}/${d.month}';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;

    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([
          state,
          StepService.instance,
          RunHistory.instance,
          HealthLog.instance,
          TrainingPlanService.instance,
        ]),
        builder: (context, _) {
          final readiness = HealthLog.instance.readiness();
          void openHealth() => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HealthScreen()),
              );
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
                  GestureDetector(
                    onTap: () => pickAndSaveAvatar(context),
                    child: ProfileAvatar.me(size: 48),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Chào $name 👋',
                            style: const TextStyle(
                                fontSize: 26, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(_weekday(DateTime.now()),
                            style: TextStyle(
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
                    Row(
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
                            style: TextStyle(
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
                  Expanded(
                    child: GestureDetector(
                      onTap: openHealth,
                      child: _StatTile(
                        label: 'Sẵn sàng',
                        value: readiness.hasData ? '${readiness.score}' : '—',
                        unit: '/100',
                        highlight: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    // Chạm → mở Tổng kết tháng
                    child: GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RecapScreen()),
                      ),
                      child: _StatTile(
                        label: 'Chạy tháng này ›',
                        value: Fmt.km(RunHistory.instance.distanceThisMonth,
                            decimals: 1),
                        unit: 'km',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: openHealth,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        readiness.hasData
                            ? '${readiness.label}. ${readiness.advice}'
                            : 'Nhập giấc ngủ và nhịp tim nghỉ để tính điểm Sẵn sàng.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        color: AppColors.textSecondary),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const _PlanCard(),
              const SizedBox(height: 24),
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
          Text(label, style: TextStyle(color: AppColors.textSecondary)),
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
                  style: TextStyle(color: AppColors.textSecondary)),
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
            style: TextStyle(
                color: AppColors.lime,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );
}

/// Thẻ giáo án trên trang chủ: bài hôm nay hoặc lời mời tạo giáo án.
class _PlanCard extends StatelessWidget {
  const _PlanCard();

  @override
  Widget build(BuildContext context) {
    final plan = TrainingPlanService.instance;
    String title;
    String sub;
    IconData icon = Icons.event_note_rounded;
    Color color = AppColors.lime;

    if (!plan.hasPlan) {
      title = 'Tạo giáo án tập luyện';
      sub = 'Lịch tập theo tuần cho mục tiêu "${AppState.instance.goal.label}"';
    } else if (plan.finished) {
      title = 'Đã hoàn thành giáo án 🎉';
      sub = 'Chạm để chọn mục tiêu tiếp theo';
    } else {
      final w = plan.todayWorkout;
      final st = w == null ? null : plan.statusOf(w);
      if (w == null) {
        final next = plan.nextWorkout;
        title = 'Hôm nay nghỉ ngơi 😌';
        sub = next == null ? 'Giáo án tuần này đã xong' : 'Tiếp theo: ${next.title}';
      } else {
        icon = w.type.icon;
        color = w.type.color;
        title = 'Hôm nay: ${w.title}';
        sub = switch (st) {
          WorkoutStatus.done => '✓ Đã hoàn thành — tuyệt vời!',
          WorkoutStatus.rest => 'Nghỉ hồi phục theo điểm Sẵn sàng',
          WorkoutStatus.skipped => 'Đã bỏ qua',
          _ => plan.tipFor(w)?.text ?? '${w.type.zone} · Tuần ${w.week + 1}/${plan.totalWeeks}',
        };
      }
    }

    return GestureDetector(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => const PlanScreen())),
      child: _Card(
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GIÁO ÁN',
                      style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),
                  if (plan.hasPlan && !plan.finished) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: plan.progress,
                        minHeight: 6,
                        backgroundColor: AppColors.surfaceLight,
                        valueColor: AlwaysStoppedAnimation(AppColors.lime),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
