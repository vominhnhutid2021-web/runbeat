import 'dart:math' as math;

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
              Text(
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
                  child: Text(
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

/// Logo RunBeat (mẫu G): người chạy màu trắng trong vòng tiến độ xanh chanh,
/// nền tối bo góc — giống biểu tượng app trên màn hình điện thoại.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(painter: _LogoPainter()),
      );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  // Dáng người chạy (toạ độ 0..1, hướng sang phải) — cùng số liệu với icon app
  static const _limbs = <List<Offset>>[
    [Offset(0.565, 0.355), Offset(0.455, 0.400), Offset(0.385, 0.485)], // tay sau
    [Offset(0.495, 0.535), Offset(0.420, 0.690), Offset(0.285, 0.735)], // chân sau
    [Offset(0.575, 0.325), Offset(0.495, 0.535)], // thân
    [Offset(0.495, 0.535), Offset(0.625, 0.620), Offset(0.590, 0.790)], // chân trước
    [Offset(0.565, 0.355), Offset(0.665, 0.445), Offset(0.745, 0.385)], // tay trước
  ];
  static const _head = Offset(0.615, 0.205);

  @override
  void paint(Canvas canvas, Size size) {
    final n = size.width;
    const k = 0.92; // chừa lề trong ô bo góc

    // Nền tối bo góc
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(n * 0.24)),
      Paint()..color = AppColors.brandDark, // logo giữ màu thương hiệu
    );

    // Vòng tiến độ: rãnh mờ + cung xanh chanh 3/4 vòng
    final c = Offset(n / 2, n / 2);
    final r = n * 0.36 * k;
    final ringW = n * 0.06 * k;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0xFF262B35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringW,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      math.pi * 1.5,
      false,
      Paint()
        ..color = AppColors.brandLime
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringW
        ..strokeCap = StrokeCap.round,
    );

    // Người chạy màu trắng
    const s = 0.58 * k;
    Offset t(Offset p) =>
        Offset(((p.dx - 0.5) * s + 0.5) * n, ((p.dy - 0.5) * s + 0.5) * n);
    final limb = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.085 * s * n
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final pts in _limbs) {
      final path = Path()..moveTo(t(pts.first).dx, t(pts.first).dy);
      for (final p in pts.skip(1)) {
        path.lineTo(t(p).dx, t(p).dy);
      }
      canvas.drawPath(path, limb);
    }
    canvas.drawCircle(t(_head), 0.072 * s * n, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _LogoPainter oldDelegate) => false;
}
