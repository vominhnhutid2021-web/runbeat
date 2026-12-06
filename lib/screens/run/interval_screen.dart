import 'package:flutter/material.dart';

import '../../services/interval_workout.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../routes/route_widgets.dart' show DemoToggle;
import 'run_launcher.dart';

/// Chọn / tự tạo bài chạy biến tốc rồi bắt đầu.
class IntervalScreen extends StatefulWidget {
  const IntervalScreen({super.key, this.suggested});

  /// Bài gợi ý (ví dụ từ giáo án hôm nay).
  final IntervalWorkout? suggested;

  @override
  State<IntervalScreen> createState() => _IntervalScreenState();
}

class _IntervalScreenState extends State<IntervalScreen> {
  /// -1 = bài gợi ý, 0..n = bài có sẵn, 99 = tự tạo
  late int _choice = widget.suggested != null ? -1 : 0;
  IntervalWorkout _custom = const IntervalWorkout(
    name: 'Bài của tôi',
    reps: 6,
    workSec: 60,
    restSec: 90,
  );
  int? _targetPace;
  bool _demo = false;
  int _speed = 1;
  bool _starting = false;

  IntervalWorkout get _selected => switch (_choice) {
        -1 => widget.suggested!,
        99 => _custom,
        _ => IntervalWorkout.presets[_choice],
      };

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      final w = _selected.copyWith(targetPace: _targetPace, clearPace: true);
      await launchRun(context, demo: _demo, speed: _speed, interval: w);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chạy biến tốc',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(
            'Xen kẽ đoạn chạy nhanh và đoạn hồi sức. App đọc hướng dẫn, đếm '
            'ngược và rung khi chuyển đoạn — bạn không cần nhìn điện thoại.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          if (widget.suggested != null) ...[
            const _Label('Gợi ý từ giáo án hôm nay'),
            _WorkoutCard(
              workout: widget.suggested!,
              selected: _choice == -1,
              onTap: () => setState(() => _choice = -1),
            ),
            const SizedBox(height: 14),
          ],

          const _Label('Bài có sẵn'),
          for (var i = 0; i < IntervalWorkout.presets.length; i++)
            _WorkoutCard(
              workout: IntervalWorkout.presets[i],
              selected: _choice == i,
              onTap: () => setState(() => _choice = i),
            ),

          const SizedBox(height: 6),
          _WorkoutCard(
            workout: _custom,
            title: 'Tự tạo bài',
            selected: _choice == 99,
            onTap: () => setState(() => _choice = 99),
          ),
          if (_choice == 99)
            _CustomEditor(
              value: _custom,
              onChanged: (w) => setState(() => _custom = w),
            ),

          const SizedBox(height: 14),
          const _Label('Lộ trình bài tập'),
          _Timeline(workout: _selected),

          const SizedBox(height: 18),
          const _Label('Pace mục tiêu đoạn nhanh'),
          Text('Chạy chậm hơn mục tiêu 20 giây/km, app sẽ nhắc "Nhanh lên".',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in const [null, 270, 300, 330, 360, 420])
                ChoiceChip(
                  label: Text(p == null ? 'Không đặt' : '${Fmt.pace(p.toDouble())} /km'),
                  selected: _targetPace == p,
                  onSelected: (_) => setState(() => _targetPace = p),
                ),
            ],
          ),

          const SizedBox(height: 18),
          DemoToggle(
            enabled: _demo,
            speed: _speed,
            onEnabled: (v) => setState(() => _demo = v),
            onSpeed: (v) => setState(() => _speed = v),
          ),
          if (_demo)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Demo: đoạn nhanh tự chạy nhanh hơn, đoạn hồi sức chậm lại. '
                'Tốc độ x1 để nghe đếm ngược 3‑2‑1.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: _starting
                ? 'Đang chuẩn bị...'
                : 'Bắt đầu · khoảng ${_selected.estMinutes} phút',
            onPressed: _starting ? null : _start,
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({
    required this.workout,
    required this.selected,
    required this.onTap,
    this.title,
  });
  final IntervalWorkout workout;
  final bool selected;
  final VoidCallback onTap;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.coral.withValues(alpha: 0.1)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: selected ? AppColors.coral : AppColors.border,
                width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(Icons.bolt_rounded,
                  color: selected ? AppColors.coral : AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(title ?? w.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15)),
                        ),
                        if (w.level.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(w.level,
                                style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('${w.summary} · ~${w.estMinutes} phút',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thanh màu thể hiện các đoạn: khởi động · nhanh/hồi sức xen kẽ · thả lỏng.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.workout});
  final IntervalWorkout workout;

  @override
  Widget build(BuildContext context) {
    final steps = workout.steps;
    // đoạn theo mét quy ra giây theo pace 5:00 để vẽ tỉ lệ
    int secOf(IntervalStep s) => s.seconds ?? (s.meters! * 0.3).round();
    final total = steps.fold<int>(0, (a, s) => a + secOf(s));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 26,
            child: Row(
              children: [
                for (final s in steps)
                  Expanded(
                    flex: (secOf(s) * 1000 / total).round().clamp(1, 100000).toInt(),
                    child: Container(
                      margin: const EdgeInsets.only(right: 1.5),
                      color: s.kind.color
                          .withValues(alpha: s.kind == IntervalKind.work ? 1 : 0.55),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            for (final k in IntervalKind.values)
              if (steps.any((s) => s.kind == k))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          color: k.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(k.label,
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
          ],
        ),
      ],
    );
  }
}

/// Trình chỉnh bài tự tạo.
class _CustomEditor extends StatelessWidget {
  const _CustomEditor({required this.value, required this.onChanged});
  final IntervalWorkout value;
  final ValueChanged<IntervalWorkout> onChanged;

  @override
  Widget build(BuildContext context) {
    final w = value;
    final byM = w.workMeters != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          _Stepper(
            label: 'Số lần',
            value: '${w.reps}',
            onMinus: w.reps > 2 ? () => onChanged(w.copyWith(reps: w.reps - 1)) : null,
            onPlus: w.reps < 20 ? () => onChanged(w.copyWith(reps: w.reps + 1)) : null,
          ),
          Row(
            children: [
              Text('Đoạn nhanh theo',
                  style: TextStyle(color: AppColors.textSecondary)),
              const Spacer(),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Thời gian')),
                  ButtonSegment(value: true, label: Text('Mét')),
                ],
                selected: {byM},
                showSelectedIcon: false,
                onSelectionChanged: (s) => onChanged(s.first
                    ? w.copyWith(clearWork: true, workMeters: 400)
                    : w.copyWith(clearWork: true, workSec: 60)),
              ),
            ],
          ),
          if (byM)
            _Stepper(
              label: 'Đoạn nhanh',
              value: '${w.workMeters!.round()} m',
              onMinus: w.workMeters! > 100
                  ? () => onChanged(w.copyWith(workMeters: w.workMeters! - 100))
                  : null,
              onPlus: w.workMeters! < 2000
                  ? () => onChanged(w.copyWith(workMeters: w.workMeters! + 100))
                  : null,
            )
          else
            _Stepper(
              label: 'Đoạn nhanh',
              value: _fmt(w.workSec!),
              onMinus: w.workSec! > 15
                  ? () => onChanged(w.copyWith(workSec: w.workSec! - 15))
                  : null,
              onPlus: w.workSec! < 600
                  ? () => onChanged(w.copyWith(workSec: w.workSec! + 15))
                  : null,
            ),
          _Stepper(
            label: 'Hồi sức',
            value: _fmt(w.restSec),
            onMinus: w.restSec > 15
                ? () => onChanged(w.copyWith(restSec: w.restSec - 15))
                : null,
            onPlus: w.restSec < 300
                ? () => onChanged(w.copyWith(restSec: w.restSec + 15))
                : null,
          ),
          _Stepper(
            label: 'Khởi động',
            value: '${w.warmupSec ~/ 60} phút',
            onMinus: w.warmupSec >= 60
                ? () => onChanged(w.copyWith(warmupSec: w.warmupSec - 60))
                : null,
            onPlus: w.warmupSec < 900
                ? () => onChanged(w.copyWith(warmupSec: w.warmupSec + 60))
                : null,
          ),
          _Stepper(
            label: 'Thả lỏng',
            value: '${w.cooldownSec ~/ 60} phút',
            onMinus: w.cooldownSec >= 60
                ? () => onChanged(w.copyWith(cooldownSec: w.cooldownSec - 60))
                : null,
            onPlus: w.cooldownSec < 600
                ? () => onChanged(w.copyWith(cooldownSec: w.cooldownSec + 60))
                : null,
          ),
        ],
      ),
    );
  }

  static String _fmt(int s) =>
      '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: AppColors.textSecondary)),
          ),
          IconButton(
            onPressed: onMinus,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 70,
            child: Text(value,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          IconButton(
            onPressed: onPlus,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      );
}
