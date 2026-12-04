import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/training_plan.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';

const _wdLong = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ nhật',
];
const _wdShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

/// Màn tự tạo / sửa giáo án: đặt lịch một tuần mẫu, số tuần và mức tăng.
class CustomPlanEditor extends StatefulWidget {
  const CustomPlanEditor({super.key, this.editing});

  /// Khác null = đang sửa giáo án tự tạo hiện tại.
  final CustomPlan? editing;

  @override
  State<CustomPlanEditor> createState() => _CustomPlanEditorState();
}

class _CustomPlanEditorState extends State<CustomPlanEditor> {
  late CustomPlan _p = widget.editing?.copy() ?? CustomPlan.empty();
  late final _name = TextEditingController(text: _p.name);
  bool _nextWeek = false;

  bool get _isEditing => widget.editing != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _editDay(int day) async {
    final slot = await showSlotEditor(
      context,
      title: _wdLong[day - 1],
      initial: _p.days[day] ??
          const PlanSlot(type: WorkoutType.easy, value: 30, byKm: false),
    );
    if (slot != null) setState(() => _p.days[day] = slot);
  }

  void _fillFrom(RunGoal g) {
    setState(() {
      _p = CustomPlan.fromTemplate(g);
      _name.text = _p.name;
    });
  }

  void _save() {
    final name = _name.text.trim();
    _p.name = name.isEmpty ? 'Giáo án của tôi' : name;
    final plan = TrainingPlanService.instance;
    if (_isEditing) {
      plan.updateCustom(_p);
    } else {
      plan.createCustom(
        _p,
        start: DateTime.now().add(Duration(days: _nextWeek ? 7 : 0)),
      );
    }
    Navigator.pop(context);
  }

  /// "3 buổi · 85 phút + 4 km"
  String _weekSummary(int w) {
    final f = _p.factorOf(w);
    var min = 0.0;
    var km = 0.0;
    for (final s in _p.days.values) {
      if (s.byKm) {
        km += s.value * f;
      } else {
        min += s.value * f;
      }
    }
    final parts = <String>[
      if (min > 0) '${(min / 5).round() * 5} phút',
      if (km > 0)
        '${PlanSlot(type: WorkoutType.easy, value: (km * 2).round() / 2, byKm: true).targetText}',
    ];
    return '${_p.days.length} buổi · ${parts.join(' + ')}';
  }

  @override
  Widget build(BuildContext context) {
    final sortedDays = List.generate(7, (i) => i + 1);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Sửa giáo án' : 'Tự tạo giáo án',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Tên giáo án',
              hintText: 'Ví dụ: Chuẩn bị giải chạy trường',
            ),
          ),
          const SizedBox(height: 18),

          const _Label('Điền sẵn từ mẫu (tùy chọn)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in RunGoal.values)
                ActionChip(
                  label: Text(PlanTemplate.of(g).title),
                  onPressed: () => _fillFrom(g),
                ),
            ],
          ),
          const SizedBox(height: 20),

          const _Label('Lịch một tuần'),
          Text('Chạm vào một ngày để đặt bài. Lịch này lặp lại mỗi tuần.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 10),
          for (final d in sortedDays) _DayRow(
            day: d,
            slot: _p.days[d],
            onTap: () => _editDay(d),
            onRemove: () => setState(() => _p.days.remove(d)),
          ),

          const SizedBox(height: 14),
          const _Label('Số tuần'),
          Row(
            children: [
              _RoundBtn(
                icon: Icons.remove_rounded,
                onTap: _p.weeks > 1 ? () => setState(() => _p.weeks--) : null,
              ),
              Expanded(
                child: Text('${_p.weeks} tuần',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w900)),
              ),
              _RoundBtn(
                icon: Icons.add_rounded,
                onTap: _p.weeks < 20 ? () => setState(() => _p.weeks++) : null,
              ),
            ],
          ),

          const SizedBox(height: 18),
          const _Label('Tăng khối lượng mỗi tuần'),
          Row(
            children: [
              for (final p in const [0, 5, 10]) ...[
                if (p != 0) const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    label: p == 0 ? 'Giữ nguyên' : '+$p%',
                    selected: _p.progression == p,
                    onTap: () => setState(() => _p.progression = p),
                  ),
                ),
              ],
            ],
          ),
          if (_p.progression > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Tuần 4, 8, 12... là tuần hồi phục: giảm nhẹ khối lượng để cơ thể thích nghi.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),

          if (_p.days.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Xem trước',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Tuần 1: ${_weekSummary(0)}'),
                  if (_p.weeks > 1)
                    Text('Tuần ${_p.weeks}: ${_weekSummary(_p.weeks - 1)}'),
                ],
              ),
            ),
          ],

          if (!_isEditing) ...[
            const SizedBox(height: 18),
            const _Label('Bắt đầu'),
            Row(
              children: [
                Expanded(
                  child: _Choice(
                    label: 'Tuần này',
                    selected: !_nextWeek,
                    onTap: () => setState(() => _nextWeek = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    label: 'Tuần sau',
                    selected: _nextWeek,
                    onTap: () => setState(() => _nextWeek = true),
                  ),
                ),
              ],
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Các buổi đã hoàn thành vẫn được giữ. Buổi bạn đã sửa riêng sẽ giữ nội dung đã sửa.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),

          const SizedBox(height: 24),
          PrimaryButton(
            label: _isEditing ? 'Lưu thay đổi' : 'Tạo giáo án',
            onPressed: _p.days.isEmpty ? null : _save,
          ),
          if (_p.days.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Thêm ít nhất một buổi tập trong tuần.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.coral, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.slot,
    required this.onTap,
    required this.onRemove,
  });
  final int day;
  final PlanSlot? slot;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = slot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: s == null ? AppColors.border : s.type.color.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: Text(_wdShort[day - 1],
                    style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
              if (s == null) ...[
                Expanded(
                  child: Text('Nghỉ',
                      style: TextStyle(color: AppColors.textSecondary)),
                ),
                TextButton.icon(
                  onPressed: onTap,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Thêm'),
                ),
              ] else ...[
                Icon(s.type.icon, color: s.type.color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s.type.label} ${s.targetText}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(s.desc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Bỏ buổi này',
                  onPressed: onRemove,
                  icon: Icon(Icons.close_rounded,
                      color: AppColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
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

class _Choice extends StatelessWidget {
  const _Choice(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border:
                Border.all(color: selected ? AppColors.lime : AppColors.border),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.textOnLime : AppColors.textPrimary,
              )),
        ),
      );
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton.filled(
        onPressed: onTap,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          disabledBackgroundColor: AppColors.surface.withValues(alpha: 0.5),
        ),
        icon: Icon(icon),
      );
}

// =====================================================================
// Bảng sửa một buổi tập
// =====================================================================

/// Mở bảng chọn loại bài, mục tiêu (phút/km) và ghi chú.
/// Trả về null nếu người dùng đóng bảng mà không lưu.
Future<PlanSlot?> showSlotEditor(
  BuildContext context, {
  required String title,
  required PlanSlot initial,
}) {
  return showModalBottomSheet<PlanSlot>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SlotSheet(title: title, initial: initial),
  );
}

class _SlotSheet extends StatefulWidget {
  const _SlotSheet({required this.title, required this.initial});
  final String title;
  final PlanSlot initial;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  late WorkoutType _type = widget.initial.type;
  late bool _byKm = widget.initial.byKm;
  late double _value = widget.initial.value;
  late final _note = TextEditingController(
    // mô tả mặc định thì để trống cho gọn, người dùng tự gõ nếu muốn
    text: widget.initial.note == PlanSlot.defaultDesc(widget.initial.type)
        ? ''
        : widget.initial.note,
  );

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  double get _step => _byKm ? 0.5 : 5;
  double get _min => _byKm ? 0.5 : 5;
  double get _max => _byKm ? 42.5 : 240;

  void _setUnit(bool km) {
    if (km == _byKm) return;
    setState(() {
      _byKm = km;
      _value = km ? 3 : 30;
    });
  }

  String get _valueText {
    if (!_byKm) return '${_value.round()}';
    return (_value == _value.roundToDouble()
            ? _value.toStringAsFixed(0)
            : _value.toStringAsFixed(1))
        .replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final presets = _byKm ? const [3.0, 5.0, 10.0, 21.0] : const [20.0, 30.0, 45.0, 60.0];
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              const Text('Loại bài',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in WorkoutType.values)
                    ChoiceChip(
                      selected: t == _type,
                      onSelected: (_) => setState(() => _type = t),
                      avatar: Icon(t.icon,
                          size: 18,
                          color: t == _type ? AppColors.textOnLime : t.color),
                      label: Text(t.label),
                      selectedColor: AppColors.lime,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: t == _type
                            ? AppColors.textOnLime
                            : AppColors.textPrimary,
                      ),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text('${_type.zone} · ${PlanSlot.defaultDesc(_type)}',
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text('Mục tiêu',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Phút')),
                      ButtonSegment(value: true, label: Text('Km')),
                    ],
                    selected: {_byKm},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => _setUnit(s.first),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _RoundBtn(
                    icon: Icons.remove_rounded,
                    onTap: _value - _step >= _min
                        ? () => setState(() => _value -= _step)
                        : null,
                  ),
                  Expanded(
                    child: Text('$_valueText ${_byKm ? 'km' : 'phút'}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w900)),
                  ),
                  _RoundBtn(
                    icon: Icons.add_rounded,
                    onTap: _value + _step <= _max
                        ? () => setState(() => _value += _step)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text(_byKm
                          ? '${p.toStringAsFixed(0)} km'
                          : '${p.toStringAsFixed(0)} phút'),
                      onPressed: () => setState(() => _value = p),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú (tùy chọn)',
                  hintText: 'Ví dụ: 8 × 1 phút nhanh – 1 phút chậm',
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: 'Lưu',
                onPressed: () => Navigator.pop(
                  context,
                  PlanSlot(
                    type: _type,
                    value: _value,
                    byKm: _byKm,
                    note: _note.text.trim(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
