import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/home_widget_service.dart';
import '../../services/interval_workout.dart';
import '../run/interval_screen.dart';
import '../../services/training_plan.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../health/health_screen.dart';
import 'custom_plan_editor.dart';

const _wdShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
const _wdLong = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ nhật',
];

String _dayText(DateTime d) => '${_wdLong[d.weekday - 1]}, ${Fmt.date(d)}';

/// Về tab Chạy để bắt đầu buổi tập (MainShell tự đóng các màn con).
void _goRun() => HomeWidgetService.openTab.value = 1;

/// Bắt đầu bài [w]: bài biến tốc mở màn hướng dẫn biến tốc,
/// các bài khác về tab Chạy.
void _startWorkout(BuildContext context, PlanWorkout w) {
  if (w.type == WorkoutType.interval) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IntervalScreen(
          suggested: IntervalWorkout.fromDescription(
            w.desc,
            name: 'Giáo án · tuần ${w.week + 1}',
          ),
        ),
      ),
    );
  } else {
    _goRun();
  }
}

/// Giáo án tập luyện: tạo theo mục tiêu, xem lịch theo tuần, đánh dấu hoàn thành.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plan = TrainingPlanService.instance;
    return ListenableBuilder(
      listenable: plan,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Giáo án tập luyện',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (plan.hasPlan && plan.isCustom)
              IconButton(
                tooltip: 'Sửa giáo án',
                icon: const Icon(Icons.edit_calendar_rounded),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          CustomPlanEditor(editing: plan.custom)),
                ),
              ),
            if (plan.hasPlan)
              IconButton(
                tooltip: 'Tạo lại giáo án',
                icon: const Icon(Icons.restart_alt_rounded),
                onPressed: () => _confirmReset(context),
              ),
          ],
        ),
        body: plan.hasPlan ? const _Overview() : const _Setup(),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tạo lại giáo án?'),
        content: const Text(
            'Tiến độ của giáo án hiện tại sẽ bị xóa. Lịch sử chạy vẫn được giữ nguyên.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Tạo lại', style: TextStyle(color: AppColors.coral)),
          ),
        ],
      ),
    );
    if (ok == true) TrainingPlanService.instance.reset();
  }
}

// =====================================================================
// Tạo giáo án
// =====================================================================

class _Setup extends StatefulWidget {
  const _Setup();

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late RunGoal _goal = AppState.instance.goal;
  int _days = 3;
  bool _nextWeek = false;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(
          'Chọn mục tiêu, app sẽ xếp lịch tập theo tuần. Buổi chạy đủ 80% '
          'mục tiêu sẽ tự được đánh dấu hoàn thành.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 18),
        const _Label('Mục tiêu'),
        for (final g in RunGoal.values) ...[
          _GoalCard(
            goal: g,
            selected: g == _goal,
            onTap: () => setState(() => _goal = g),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        const _Label('Số buổi mỗi tuần'),
        Row(
          children: [
            Expanded(
              child: _Chip(
                label: '3 buổi',
                sub: 'T3 · T5 · CN',
                selected: _days == 3,
                onTap: () => setState(() => _days = 3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Chip(
                label: '4 buổi',
                sub: 'T2 · T4 · T6 · CN',
                selected: _days == 4,
                onTap: () => setState(() => _days = 4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const _Label('Bắt đầu'),
        Row(
          children: [
            Expanded(
              child: _Chip(
                label: 'Tuần này',
                sub: 'Bài đã qua có thể bù',
                selected: !_nextWeek,
                onTap: () => setState(() => _nextWeek = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Chip(
                label: 'Tuần sau',
                sub: 'Từ Thứ Hai tới',
                selected: _nextWeek,
                onTap: () => setState(() => _nextWeek = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        PrimaryButton(
          label: 'Tạo giáo án mẫu',
          onPressed: () => TrainingPlanService.instance.create(
            _goal,
            days: _days,
            start: DateTime.now().add(Duration(days: _nextWeek ? 7 : 0)),
          ),
        ),
        const SizedBox(height: 12),
        SecondaryButton(
          label: 'Tự tạo giáo án',
          icon: Icons.edit_calendar_rounded,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CustomPlanEditor()),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Giáo án chỉ mang tính tham khảo, không thay thế lời khuyên y tế. '
          'Thấy đau hoặc chóng mặt hãy dừng lại nghỉ.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard(
      {required this.goal, required this.selected, required this.onTap});
  final RunGoal goal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = PlanTemplate.of(goal);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.lime.withValues(alpha: 0.12)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? AppColors.lime : AppColors.border,
              width: selected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${t.title} · ${t.weeks.length} tuần',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(t.summary,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13)),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.lime : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.sub,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: selected ? AppColors.lime : AppColors.border),
          ),
          child: Column(
            children: [
              Text(label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color:
                        selected ? AppColors.textOnLime : AppColors.textPrimary,
                  )),
              const SizedBox(height: 2),
              Text(sub,
                  style: TextStyle(
                    fontSize: 11,
                    color: selected
                        ? AppColors.textOnLime.withValues(alpha: 0.75)
                        : AppColors.textSecondary,
                  )),
            ],
          ),
        ),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );
}

// =====================================================================
// Tổng quan giáo án
// =====================================================================

class _Overview extends StatefulWidget {
  const _Overview();

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  late int _week = TrainingPlanService.instance.currentWeek;

  @override
  Widget build(BuildContext context) {
    final plan = TrainingPlanService.instance;
    final week = _week.clamp(0, plan.totalWeeks - 1).toInt();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        // ---- Tiến độ ----
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.lime.withValues(alpha: 0.25),
                AppColors.surface,
              ],
            ),
            border: Border.all(color: AppColors.lime.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(plan.title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(
                'Tuần ${plan.currentWeek + 1}/${plan.totalWeeks} · '
                '${plan.sessionsPerWeek} buổi/tuần'
                '${plan.isCustom ? ' · tự tạo' : ''}',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: plan.progress,
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceLight,
                  valueColor: AlwaysStoppedAnimation(AppColors.lime),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Đã xong ${plan.doneCount}/${plan.workouts.length} buổi '
                '(${(plan.progress * 100).round()}%)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (plan.finished)
          _FinishedCard(onNew: plan.reset)
        else
          const _TodayCard(),

        // ---- Chọn tuần ----
        const SizedBox(height: 22),
        SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: plan.totalWeeks,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final ws = plan.weekOf(i);
              final done = ws
                  .where((w) =>
                      plan.statusOf(w) == WorkoutStatus.done ||
                      plan.statusOf(w) == WorkoutStatus.rest)
                  .length;
              final sel = i == week;
              return GestureDetector(
                onTap: () => setState(() => _week = i),
                child: Container(
                  width: 58,
                  decoration: BoxDecoration(
                    color: sel ? AppColors.lime : AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: i == plan.currentWeek
                            ? AppColors.lime
                            : AppColors.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Tuần ${i + 1}',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: sel
                                  ? AppColors.textOnLime
                                  : AppColors.textSecondary)),
                      Text('$done/${ws.length}',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: sel
                                  ? AppColors.textOnLime
                                  : AppColors.textPrimary)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        for (final w in plan.weekOf(week)) _WorkoutTile(workout: w),
      ],
    );
  }
}

class _FinishedCard extends StatelessWidget {
  const _FinishedCard({required this.onNew});
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Icon(Icons.emoji_events_rounded, size: 48, color: AppColors.lime),
            const SizedBox(height: 8),
            const Text('Bạn đã đi hết giáo án! 🎉',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Chọn mục tiêu tiếp theo để giữ phong độ.',
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 14),
            PrimaryButton(label: 'Tạo giáo án mới', onPressed: onNew),
          ],
        ),
      );
}

/// Bài hôm nay + lời khuyên theo điểm Sẵn sàng.
class _TodayCard extends StatelessWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context) {
    final plan = TrainingPlanService.instance;
    final w = plan.todayWorkout;

    if (w == null) {
      final next = plan.nextWorkout;
      return _Box(
        child: Row(
          children: [
            const Text('😌', style: TextStyle(fontSize: 32)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Hôm nay là ngày nghỉ',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    next == null
                        ? 'Đi bộ nhẹ, giãn cơ để hồi phục.'
                        : 'Bài tiếp theo: ${_dayText(next.date)} — ${next.title}',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final status = plan.statusOf(w);
    final tip = status == WorkoutStatus.today ? plan.tipFor(w) : null;
    final noData = status == WorkoutStatus.today && tip == null;

    return _Box(
      border: w.type.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('BÀI HÔM NAY',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.textSecondary)),
              const Spacer(),
              _StatusBadge(status),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _TypeIcon(w.type, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900)),
                    Text(w.type.zone,
                        style: TextStyle(
                            color: w.type.color, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(w.desc),

          if (tip != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (tip.suggestEasy || tip.suggestRest
                        ? AppColors.zone4
                        : AppColors.lime)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.monitor_heart_rounded,
                          size: 18,
                          color: tip.suggestEasy || tip.suggestRest
                              ? AppColors.zone4
                              : AppColors.lime),
                      const SizedBox(width: 8),
                      Expanded(child: Text(tip.text)),
                    ],
                  ),
                  if (tip.suggestEasy || tip.suggestRest) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (tip.suggestEasy && !plan.isSwitched(w))
                          OutlinedButton(
                            onPressed: () => plan.switchToEasy(w),
                            child: const Text('Đổi sang chạy nhẹ'),
                          ),
                        if (tip.suggestRest)
                          OutlinedButton(
                            onPressed: () => plan.switchToRest(w),
                            child: const Text('Nghỉ hôm nay'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (noData) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const HealthScreen())),
              child: Text(
                '› Nhập giấc ngủ và nhịp tim nghỉ để app điều chỉnh bài theo điểm Sẵn sàng',
                style: TextStyle(
                    color: AppColors.lime,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ],
          if (status == WorkoutStatus.today) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              label: w.type == WorkoutType.interval
                  ? 'Bắt đầu biến tốc'
                  : 'Bắt đầu chạy',
              onPressed: () => _startWorkout(context, w),
            ),
          ],
          if (status == WorkoutStatus.done || status == WorkoutStatus.rest) ...[
            const SizedBox(height: 10),
            Text(
              status == WorkoutStatus.done
                  ? 'Tuyệt vời, bài hôm nay đã xong! Nghỉ ngơi và uống đủ nước nhé.'
                  : 'Hôm nay nghỉ hồi phục — ngủ đủ giấc để mai tập tốt hơn.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.border});
  final Widget child;
  final Color? border;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: border?.withValues(alpha: 0.6) ?? AppColors.border),
        ),
        child: child,
      );
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon(this.type, {this.size = 40});
  final WorkoutType type;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: type.color.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(type.icon, color: type.color, size: size * 0.52),
      );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.status);
  final WorkoutStatus status;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (status) {
      WorkoutStatus.done => ('✓ Đã xong', AppColors.lime),
      WorkoutStatus.rest => ('Nghỉ hồi phục', AppColors.zone2),
      WorkoutStatus.skipped => ('Bỏ qua', AppColors.textSecondary),
      WorkoutStatus.missed => ('Bị lỡ', AppColors.coral),
      WorkoutStatus.today => ('Hôm nay', AppColors.zone4),
      WorkoutStatus.upcoming => ('Sắp tới', AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  const _WorkoutTile({required this.workout});
  final PlanWorkout workout;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    final status = TrainingPlanService.instance.statusOf(w);
    final faded =
        status == WorkoutStatus.skipped || status == WorkoutStatus.rest;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showDetail(context, w),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: status == WorkoutStatus.today
                    ? AppColors.zone4
                    : AppColors.border),
          ),
          child: Opacity(
            opacity: faded ? 0.55 : 1,
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Column(
                    children: [
                      Text(_wdShort[w.date.weekday - 1],
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 15)),
                      Text(Fmt.date(w.date),
                          style: TextStyle(
                              fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _TypeIcon(w.type),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            decoration: status == WorkoutStatus.skipped
                                ? TextDecoration.lineThrough
                                : null,
                          )),
                      const SizedBox(height: 4),
                      _StatusBadge(status),
                    ],
                  ),
                ),
                Icon(
                  switch (status) {
                    WorkoutStatus.done => Icons.check_circle_rounded,
                    WorkoutStatus.rest => Icons.hotel_rounded,
                    WorkoutStatus.skipped => Icons.remove_circle_outline_rounded,
                    WorkoutStatus.missed => Icons.error_outline_rounded,
                    _ => Icons.chevron_right_rounded,
                  },
                  color: status == WorkoutStatus.done
                      ? AppColors.lime
                      : AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// Chi tiết một buổi
// =====================================================================

void _showDetail(BuildContext context, PlanWorkout w) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final plan = TrainingPlanService.instance;
      final status = plan.statusOf(w);
      final run = plan.runOf(w);
      void act(VoidCallback f) {
        f();
        Navigator.pop(ctx);
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _TypeIcon(w.type, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(w.title,
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w900)),
                        Text(
                            '${_dayText(w.date)} · Tuần ${w.week + 1} · ${w.type.zone}',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _StatusBadge(status),
              const SizedBox(height: 10),
              Text(w.desc, style: const TextStyle(fontSize: 15)),
              if (run != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Đã hoàn thành bằng buổi ${run.name.toLowerCase()} '
                  '${Fmt.km(run.distance)} km · ${Fmt.duration(run.duration)} '
                  '· pace ${Fmt.pace(run.avgPace)}/km',
                  style: TextStyle(
                      color: AppColors.lime, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 18),
              if (status == WorkoutStatus.today) ...[
                PrimaryButton(
                    label: 'Bắt đầu chạy',
                    onPressed: () {
                      Navigator.pop(ctx);
                      _startWorkout(context, w);
                    }),
                const SizedBox(height: 10),
              ],
              if (status == WorkoutStatus.done ||
                  status == WorkoutStatus.skipped ||
                  status == WorkoutStatus.rest ||
                  plan.isSwitched(w))
                SecondaryButton(
                  label: 'Hoàn tác',
                  icon: Icons.undo_rounded,
                  onPressed: () => act(() => plan.undo(w)),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => act(() => plan.skip(w)),
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        label: const Text('Bỏ qua'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => act(() => plan.markDone(w)),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Đã hoàn thành'),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 4),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final slot = await showSlotEditor(
                        context,
                        title: 'Sửa bài ${_dayText(w.date)}',
                        initial: plan.slotOf(w),
                      );
                      if (slot != null) plan.editWorkout(w, slot);
                    },
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Sửa bài này'),
                  ),
                  if (plan.isEdited(w))
                    TextButton.icon(
                      onPressed: () => act(() => plan.restoreWorkout(w)),
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: const Text('Về bài gốc'),
                    ),
                ],
              ),
              Text(
                'Mẹo: chạy bằng app đủ 80% mục tiêu thì bài tự được đánh dấu.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    },
  );
}
