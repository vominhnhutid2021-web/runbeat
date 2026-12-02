import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/line_chart_painter.dart';
import 'login_screen.dart';
import 'profile_setup_screen.dart';
import 'register_screen.dart';

/// Màn 1: Chào mừng.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _chartPoints = [
    Offset(0.08, 0.88),
    Offset(0.24, 0.66),
    Offset(0.38, 0.73),
    Offset(0.52, 0.47),
    Offset(0.66, 0.54),
    Offset(0.80, 0.23),
    Offset(0.93, 0.13),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),
              const AppLogo(),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CustomPaint(
                    painter: LineChartPainter(points: _chartPoints),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Chạy mỗi ngày,\ntheo dõi mọi bước',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Bản đồ, nhịp tim và nhạc trong một ứng dụng.',
                style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 32),
              PrimaryButton(
                label: 'Tạo tài khoản',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                ),
              ),
              const SizedBox(height: 14),
              SecondaryButton(
                label: 'Đăng nhập',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () {
                    AppState.instance.continueAsGuest();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ProfileSetupScreen()),
                    );
                  },
                  child: const Text(
                    'Dùng thử không cần tài khoản',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logo RunBeat: ô vuông bo góc xanh chanh với nét gấp khúc.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(
        Icons.show_chart_rounded,
        color: AppColors.textOnLime,
        size: size * 0.62,
      ),
    );
  }
}
