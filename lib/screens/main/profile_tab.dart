import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../onboarding/register_screen.dart';
import '../onboarding/welcome_screen.dart';

/// Hồ sơ: hiển thị thông tin đã nhập ở bước mở đầu.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  String _fmt(double? v, String unit) =>
      v == null ? 'Chưa nhập' : '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} $unit';

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;

    return SafeArea(
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Hồ sơ',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 24),
            Row(
              children: [
                const CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.lime,
                  child: Icon(Icons.person, size: 36, color: AppColors.textOnLime),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.isGuest ? 'Khách' : (s.name ?? 'Người chạy'),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.isGuest
                            ? 'Đang dùng thử — dữ liệu chỉ lưu trên máy'
                            : (s.email ?? ''),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      if (!s.isGuest) ...[
                        const SizedBox(height: 4),
                        const Row(
                          children: [
                            Icon(Icons.cloud_done_rounded,
                                size: 16, color: AppColors.lime),
                            SizedBox(width: 6),
                            Text('Đã đồng bộ với tài khoản',
                                style: TextStyle(
                                    color: AppColors.lime, fontSize: 13)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            _InfoRow('Chiều cao', _fmt(s.heightCm, 'cm')),
            _InfoRow('Cân nặng', _fmt(s.weightKg, 'kg')),
            _InfoRow('Tuổi', s.age == null ? 'Chưa nhập' : '${s.age}'),
            _InfoRow('BMI', s.bmi == null ? '—' : s.bmi!.toStringAsFixed(1)),
            _InfoRow('Nhịp tim tối đa (ước tính)',
                s.maxHeartRate == null ? '—' : '${s.maxHeartRate} bpm'),
            _InfoRow('Mục tiêu', s.goal.label),
            _InfoRow('Mục tiêu bước/ngày', '${s.dailyStepGoal}'),
            const SizedBox(height: 32),
            SecondaryButton(
              label: s.isGuest ? 'Tạo tài khoản để lưu lên mây' : 'Đăng xuất',
              icon: s.isGuest ? Icons.cloud_upload_rounded : Icons.logout_rounded,
              onPressed: () async {
                if (AuthService.isSignedIn) {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: AppColors.surface,
                      title: const Text('Đăng xuất?'),
                      content: const Text(
                          'Lịch sử chạy đã được lưu trên tài khoản. Đăng nhập lại để xem tiếp.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Hủy',
                              style:
                                  TextStyle(color: AppColors.textSecondary)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Đăng xuất',
                              style: TextStyle(color: AppColors.coral)),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  await AuthService.logout();
                } else {
                  // Khách: tạo tài khoản, dữ liệu dùng thử sẽ được đưa lên mây
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const RegisterScreen()));
                  return;
                }
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
                child: Text(label,
                    style: const TextStyle(color: AppColors.textSecondary))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
