import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/auth_service.dart';
import '../main/main_shell.dart';
import 'profile_setup_screen.dart';

/// Đăng nhập bằng Google rồi chuyển màn phù hợp.
/// Trả về thông báo lỗi (nếu có) để màn gọi hiển thị.
Future<String?> continueWithGoogle(BuildContext context) async {
  try {
    final isNew = await AuthService.signInWithGoogle();
    if (isNew == null) return null; // người dùng bấm hủy
    if (!context.mounted) return null;
    // Tài khoản đã có hồ sơ trên mây → vào thẳng trang chủ,
    // tài khoản mới → nhập chiều cao, cân nặng, mục tiêu
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => AppState.instance.onboarded
            ? const MainShell()
            : const ProfileSetupScreen(),
      ),
      (route) => false,
    );
    return null;
  } on AuthError catch (e) {
    return e.message;
  }
}
