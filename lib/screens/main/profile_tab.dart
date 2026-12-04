import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/auth_service.dart';
import '../health/health_screen.dart';
import '../plan/plan_screen.dart';
import '../recap/recap_screen.dart';
import '../../services/run_tracker.dart';
import '../../services/theme_service.dart';
import 'main_shell.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/avatar_picker.dart';
import '../../widgets/profile_avatar.dart';
import '../profile/edit_profile_screen.dart';
import '../onboarding/register_screen.dart';
import '../onboarding/welcome_screen.dart';

/// Hồ sơ: hiển thị thông tin đã nhập ở bước mở đầu.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  void _openEdit(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const EditProfileScreen()),
      );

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
            Row(
              children: [
                const Expanded(
                  child: Text('Hồ sơ',
                      style:
                          TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: 'Chỉnh sửa hồ sơ',
                  onPressed: () => _openEdit(context),
                  icon: Icon(Icons.edit_rounded, color: AppColors.lime),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                // Chạm vào ảnh → mở bảng chọn avatar chibi / thư viện / chụp ảnh
                GestureDetector(
                  onTap: () => pickAndSaveAvatar(context),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ProfileAvatar.me(size: 72),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppColors.lime,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.background, width: 2.5),
                          ),
                          child: Icon(Icons.photo_camera_rounded,
                              size: 14, color: AppColors.textOnLime),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (s.name?.isNotEmpty ?? false)
                            ? s.name!
                            : (s.isGuest ? 'Khách' : 'Người chạy'),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.isGuest
                            ? 'Đang dùng thử — dữ liệu chỉ lưu trên máy'
                            : s.contact,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      if (!s.isGuest) ...[
                        const SizedBox(height: 4),
                        Row(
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
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.lime,
                  side: BorderSide(color: AppColors.lime),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => _openEdit(context),
                icon: const Icon(Icons.manage_accounts_rounded),
                label: const Text('Chỉnh sửa hồ sơ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 16),
            _InfoRow('Chiều cao', _fmt(s.heightCm, 'cm')),
            _InfoRow('Cân nặng', _fmt(s.weightKg, 'kg')),
            _InfoRow('Tuổi', s.age == null ? 'Chưa nhập' : '${s.age}'),
            _InfoRow('BMI', s.bmi == null ? '—' : s.bmi!.toStringAsFixed(1)),
            _InfoRow('Nhịp tim tối đa (ước tính)',
                s.maxHeartRate == null ? '—' : '${s.maxHeartRate} bpm'),
            _InfoRow('Mục tiêu', s.goal.label),
            _InfoRow('Mục tiêu bước/ngày', '${s.dailyStepGoal}'),
            const SizedBox(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.monitor_heart_rounded,
                  color: AppColors.lime),
              title: const Text('Sức khỏe',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Nhật ký, điểm Sẵn sàng, vùng nhịp tim',
                  style: TextStyle(color: AppColors.textSecondary)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HealthScreen()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_note_rounded, color: AppColors.lime),
              title: const Text('Giáo án tập luyện',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Lịch tập theo tuần theo mục tiêu của bạn',
                  style: TextStyle(color: AppColors.textSecondary)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PlanScreen()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.auto_graph_rounded, color: AppColors.lime),
              title: const Text('Tổng kết tháng / năm',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Tổng km, kỷ lục, thói quen — xuất ảnh chia sẻ',
                  style: TextStyle(color: AppColors.textSecondary)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RecapScreen()),
              ),
            ),
            const SizedBox(height: 8),
            const _ThemePicker(),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.textOnLime,
              activeTrackColor: AppColors.lime,
              title: const Text('Giọng nói khi chạy',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Chỉ dẫn rẽ, cảnh báo lệch đường',
                  style: TextStyle(color: AppColors.textSecondary)),
              value: s.voiceEnabled,
              onChanged: (v) => s.setVoice(enabled: v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.textOnLime,
              activeTrackColor: AppColors.lime,
              title: const Text('Báo mỗi km',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Đọc quãng đường và pace trung bình',
                  style: TextStyle(color: AppColors.textSecondary)),
              value: s.kmAnnouncements,
              onChanged: s.voiceEnabled
                  ? (v) => s.setVoice(kmAnnounce: v)
                  : null,
            ),
            const SizedBox(height: 24),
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
                          child: Text('Hủy',
                              style:
                                  TextStyle(color: AppColors.textSecondary)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text('Đăng xuất',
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
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(color: AppColors.textSecondary))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

/// Chọn giao diện Tối / Sáng / Theo máy.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker();

  void _select(BuildContext context, AppThemeMode m) {
    if (RunTracker.instance.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Hãy kết thúc buổi chạy trước khi đổi giao diện.')));
      return;
    }
    // App sẽ được dựng lại với màu mới → mở lại tab Hồ sơ
    final before = ThemeService.instance.generation;
    MainShell.restoreIndex = 4;
    ThemeService.instance.setMode(m);
    // Màu không đổi (ví dụ chọn "Theo máy" khi máy đang tối) → không dựng lại
    if (ThemeService.instance.generation == before) {
      MainShell.restoreIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ThemeService.instance,
        builder: (context, _) => _buildPicker(context),
      );

  Widget _buildPicker(BuildContext context) {
    final current = ThemeService.instance.mode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Giao diện',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final m in AppThemeMode.values) ...[
              if (m != AppThemeMode.values.first) const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _select(context, m),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: m == current ? AppColors.lime : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color:
                              m == current ? AppColors.lime : AppColors.border),
                    ),
                    child: Column(
                      children: [
                        Icon(m.icon,
                            color: m == current
                                ? AppColors.textOnLime
                                : AppColors.textPrimary),
                        const SizedBox(height: 4),
                        Text(m.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: m == current
                                  ? AppColors.textOnLime
                                  : AppColors.textPrimary,
                            )),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
