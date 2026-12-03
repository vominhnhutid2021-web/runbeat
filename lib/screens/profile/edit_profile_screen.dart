import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../services/auth_service.dart';
import '../../services/friends_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/avatar_picker.dart';
import '../../widgets/profile_avatar.dart';
import '../onboarding/login_screen.dart' show ErrorBox, Validators;

/// Màn "Chỉnh sửa hồ sơ": ảnh đại diện, tên, chỉ số cơ thể, mục tiêu.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _state = AppState.instance;
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: _state.name ?? '');
  late final _height = TextEditingController(text: _fmt(_state.heightCm));
  late final _weight = TextEditingController(text: _fmt(_state.weightKg));
  late final _email = TextEditingController(
      text: _state.isGuest ? 'Đang dùng thử' : _state.contact);
  late final _birth = TextEditingController(
      text: _state.birthDate == null ? '' : _dateText(_state.birthDate!));

  late String? _avatar = _state.avatarBase64;
  late int? _preset = _state.avatarPreset;
  late DateTime? _birthDate = _state.birthDate;
  late RunGoal _goal = _state.goal;
  late int _stepGoal = _state.dailyStepGoal;

  bool _saving = false;
  bool _dirty = false;

  static const _stepGoals = [6000, 8000, 10000, 12000, 15000];

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _height, _weight]) {
      c.addListener(() => _dirty = true);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    _weight.dispose();
    _birth.dispose();
    _email.dispose();
    super.dispose();
  }

  static String _fmt(double? v) => v == null
      ? ''
      : (v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

  static String _dateText(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  // ===================== Ảnh đại diện =====================

  Future<void> _showAvatarOptions() async {
    final choice = await showAvatarPicker(
      context,
      currentBase64: _avatar,
      currentPreset: _preset,
    );
    if (choice == null) return;
    setState(() {
      _avatar = choice.base64;
      _preset = choice.preset;
      _dirty = true;
    });
  }

  // ===================== Ngày sinh =====================

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 20),
      firstDate: DateTime(now.year - 100),
      lastDate: DateTime(now.year - 5),
      helpText: 'Chọn ngày sinh',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked == null) return;
    setState(() {
      _birthDate = picked;
      _birth.text = _dateText(picked);
      _dirty = true;
    });
  }

  // ===================== Lưu =====================

  String? _validateNumber(String? v, int min, int max, String unit) {
    if (v == null || v.trim().isEmpty) return null; // không bắt buộc
    final n = double.tryParse(v.replaceAll(',', '.'));
    if (n == null || n < min || n > max) return '$min–$max $unit';
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final name = _name.text.trim();
    try {
      _state.setAvatar(base64: _avatar, preset: _preset);
      _state.updateProfile(
        name: name,
        heightCm: double.tryParse(_height.text.replaceAll(',', '.')),
        weightKg: double.tryParse(_weight.text.replaceAll(',', '.')),
        birthDate: _birthDate,
        goal: _goal,
        dailyStepGoal: _stepGoal,
      );
      // Đã đăng nhập: cập nhật tên trên tài khoản và bảng xếp hạng
      if (AuthService.isSignedIn) {
        await AuthService.updateDisplayName(name);
        await FriendsService.instance.publishMyStats();
        await FriendsService.instance.refresh();
      }
      if (!mounted) return;
      _dirty = false;
      Navigator.pop(context);
      _toast('Đã lưu hồ sơ');
    } on AuthError catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Bỏ thay đổi?'),
        content: const Text('Các thay đổi chưa được lưu sẽ mất.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ở lại',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Bỏ thay đổi', style: TextStyle(color: AppColors.coral)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final numberFormatter = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Chỉnh sửa hồ sơ',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: [
              // ---------- Ảnh đại diện ----------
              Center(
                child: GestureDetector(
                  onTap: _showAvatarOptions,
                  child: Stack(
                    children: [
                      ProfileAvatar(
                        base64: _avatar,
                        preset: _preset,
                        name: _name.text,
                        size: 112,
                        highlight: true,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.background, width: 3),
                          ),
                          child: const Icon(Icons.photo_camera_rounded,
                              size: 18, color: AppColors.textOnLime),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _showAvatarOptions,
                  child: const Text('Đổi ảnh đại diện',
                      style: TextStyle(color: AppColors.lime)),
                ),
              ),
              const SizedBox(height: 12),

              // ---------- Thông tin ----------
              AppTextField(
                label: 'Họ và tên',
                hint: 'Nguyễn Văn A',
                controller: _name,
                validator: (v) => Validators.notEmpty(v, 'họ và tên'),
              ),
              const SizedBox(height: 18),
              AppTextField(
                label: (_state.email?.isNotEmpty ?? false) || _state.isGuest
                    ? 'Email'
                    : 'Số điện thoại',
                controller: _email,
                readOnly: true,
                suffixIcon: const Icon(Icons.lock_outline_rounded,
                    color: AppColors.textSecondary, size: 18),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _NumberField(
                      label: 'Chiều cao (cm)',
                      controller: _height,
                      formatters: numberFormatter,
                      validator: (v) => _validateNumber(v, 100, 250, 'cm'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _NumberField(
                      label: 'Cân nặng (kg)',
                      controller: _weight,
                      formatters: numberFormatter,
                      validator: (v) => _validateNumber(v, 25, 250, 'kg'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              AppTextField(
                label: 'Ngày sinh',
                hint: 'dd/mm/yyyy',
                controller: _birth,
                readOnly: true,
                onTap: _pickBirthDate,
                suffixIcon: const Icon(Icons.calendar_today_outlined,
                    color: AppColors.textSecondary, size: 20),
              ),
              const SizedBox(height: 24),

              // ---------- Mục tiêu ----------
              const Text('Mục tiêu chạy',
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final g in RunGoal.values)
                    ChoiceChipButton(
                      label: g.label,
                      selected: _goal == g,
                      onTap: () => setState(() {
                        _goal = g;
                        _dirty = true;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              const Text('Mục tiêu bước mỗi ngày',
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final g in _stepGoals)
                    ChoiceChip(
                      label: Text('${g ~/ 1000}.000'),
                      selected: _stepGoal == g,
                      showCheckmark: false,
                      selectedColor: AppColors.lime,
                      backgroundColor: AppColors.surface,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _stepGoal == g
                            ? AppColors.textOnLime
                            : AppColors.textPrimary,
                      ),
                      onSelected: (_) => setState(() {
                        _stepGoal = g;
                        _dirty = true;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 32),
              PrimaryButton(
                label: _saving ? 'Đang lưu...' : 'Lưu thay đổi',
                onPressed: _saving ? null : _save,
              ),

              // ---------- Bảo mật ----------
              // Tài khoản số điện thoại không có mật khẩu → ẩn mục này
              if (AuthService.isSignedIn && AuthService.hasPassword) ...[
                const SizedBox(height: 28),
                const Divider(color: AppColors.border),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      const Icon(Icons.key_rounded, color: AppColors.lime),
                  title: const Text('Đổi mật khẩu',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: AppColors.surface,
                    shape: const RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(28)),
                    ),
                    builder: (_) => const _ChangePasswordSheet(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.controller,
    required this.formatters,
    required this.validator,
  });
  final String label;
  final TextEditingController controller;
  final List<TextInputFormatter> formatters;
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 15, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: formatters,
            validator: validator,
            style: const TextStyle(fontSize: 17),
          ),
        ],
      );
}

/// Bảng đổi mật khẩu (tự quản lý các ô nhập để không lỗi khi đóng).
class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthService.changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
          const SnackBar(content: Text('Đã đổi mật khẩu thành công')));
    } on AuthError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Đổi mật khẩu',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 18),
                AppTextField(
                  label: 'Mật khẩu hiện tại',
                  controller: _current,
                  obscureText: true,
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Nhập mật khẩu hiện tại' : null,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Mật khẩu mới',
                  hint: 'Tối thiểu 8 ký tự',
                  controller: _new,
                  obscureText: true,
                  validator: Validators.password,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Nhập lại mật khẩu mới',
                  controller: _confirm,
                  obscureText: true,
                  validator: (v) =>
                      v != _new.text ? 'Mật khẩu nhập lại không khớp' : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  ErrorBox(message: _error!),
                ],
                const SizedBox(height: 20),
                PrimaryButton(
                  label: _busy ? 'Đang đổi...' : 'Đổi mật khẩu',
                  onPressed: _busy ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
