import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_text_field.dart';
import 'permissions_screen.dart';

/// Màn 4: Giới thiệu về bạn — chiều cao, cân nặng, ngày sinh, mục tiêu.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _birth = TextEditingController();
  DateTime? _birthDate;
  RunGoal _goal = AppState.instance.goal;

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    _birth.dispose();
    super.dispose();
  }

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
    if (picked != null) {
      setState(() {
        _birthDate = picked;
        _birth.text = _formatDate(picked);
      });
    }
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String? _validateNumber(String? v, int min, int max, String unit) {
    if (v == null || v.isEmpty) return null; // không bắt buộc
    final n = double.tryParse(v.replaceAll(',', '.'));
    if (n == null || n < min || n > max) return '$min–$max $unit';
    return null;
  }

  void _next() {
    if (!_formKey.currentState!.validate()) return;
    AppState.instance.saveProfile(
      heightCm: double.tryParse(_height.text.replaceAll(',', '.')),
      weightKg: double.tryParse(_weight.text.replaceAll(',', '.')),
      birthDate: _birthDate,
      goal: _goal,
    );
    _goToPermissions();
  }

  void _goToPermissions() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PermissionsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final numberFormatter = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    const Text(
                      'Giới thiệu về bạn',
                      style:
                          TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Dùng để tính calo và vùng nhịp tim\nchính xác hơn.',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _NumberField(
                            label: 'Chiều cao (cm)',
                            hint: '170',
                            controller: _height,
                            formatters: numberFormatter,
                            validator: (v) =>
                                _validateNumber(v, 100, 250, 'cm'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _NumberField(
                            label: 'Cân nặng (kg)',
                            hint: '65',
                            controller: _weight,
                            formatters: numberFormatter,
                            validator: (v) => _validateNumber(v, 25, 250, 'kg'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AppTextField(
                      label: 'Ngày sinh',
                      hint: 'dd/mm/yyyy',
                      controller: _birth,
                      readOnly: true,
                      onTap: _pickBirthDate,
                      suffixIcon: const Icon(
                        Icons.calendar_today_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Mục tiêu của bạn',
                      style: TextStyle(
                          fontSize: 15, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final g in RunGoal.values)
                          ChoiceChipButton(
                            label: g.label,
                            selected: _goal == g,
                            onTap: () => setState(() => _goal = g),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: PrimaryButton(label: 'Tiếp tục', onPressed: _next),
              ),
              TextButton(
                onPressed: _goToPermissions,
                child: const Text(
                  'Bỏ qua',
                  style:
                      TextStyle(fontSize: 15, color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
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
    required this.hint,
    required this.controller,
    required this.formatters,
    required this.validator,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final List<TextInputFormatter> formatters;
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return Column(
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
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }
}
