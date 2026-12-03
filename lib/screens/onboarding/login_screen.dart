import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/text_input_dialog.dart';
import '../main/main_shell.dart';
import 'google_sign_in_flow.dart';
import 'profile_setup_screen.dart';
import 'register_screen.dart';

/// Màn 2: Đăng nhập bằng Firebase Authentication.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _loading = false;
  bool _googleLoading = false;
  String? _error;

  Future<void> _google() async {
    setState(() {
      _googleLoading = true;
      _error = null;
    });
    final err = await continueWithGoogle(context);
    if (!mounted) return;
    setState(() {
      _googleLoading = false;
      _error = err;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthService.login(
        email: _email.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      // Tài khoản đã có hồ sơ trên mây → vào thẳng trang chủ
      if (AppState.instance.onboarded) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainShell()),
          (route) => false,
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
        );
      }
    } on AuthError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = await showTextInputDialog(
      context,
      title: 'Quên mật khẩu',
      message:
          'Nhập email đã đăng ký, RunBeat sẽ gửi đường link để đặt lại mật khẩu.',
      initialText: _email.text.trim(),
      hint: 'ten@email.com',
      confirmText: 'Gửi',
      keyboardType: TextInputType.emailAddress,
    );
    if (email == null || !mounted) return;

    final invalid = Validators.email(email);
    String message;
    if (invalid != null) {
      message = invalid;
    } else {
      try {
        await AuthService.sendPasswordReset(email);
        message = 'Đã gửi email đặt lại mật khẩu tới $email. '
            'Hãy kiểm tra cả hộp thư Spam.';
      } on AuthError catch (e) {
        message = e.message;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            children: [
              const Text(
                'Chào mừng trở lại',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Đăng nhập để đồng bộ lịch sử chạy.',
                style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 32),
              AppTextField(
                label: 'Email',
                hint: 'ten@email.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
              const SizedBox(height: 20),
              AppTextField(
                label: 'Mật khẩu',
                hint: 'Nhập mật khẩu',
                controller: _password,
                obscureText: _hidePassword,
                validator: Validators.password,
                suffixIcon: IconButton(
                  icon: Icon(
                    _hidePassword ? Icons.visibility_off : Icons.visibility,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _loading ? null : _forgotPassword,
                  child: const Text(
                    'Quên mật khẩu?',
                    style: TextStyle(
                      color: AppColors.lime,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.lime,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                ErrorBox(message: _error!),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 12),
              PrimaryButton(
                label: _loading ? 'Đang đăng nhập...' : 'Đăng nhập',
                onPressed: _loading ? null : _login,
              ),
              const SizedBox(height: 24),
              const _OrDivider(),
              const SizedBox(height: 24),
              SecondaryButton(
                label: _googleLoading
                    ? 'Đang mở Google...'
                    : 'Tiếp tục với Google',
                icon: Icons.g_mobiledata,
                onPressed: _loading || _googleLoading ? null : _google,
              ),
              const SizedBox(height: 40),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Chưa có tài khoản? ',
                      style: TextStyle(color: AppColors.textSecondary)),
                  GestureDetector(
                    onTap: () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                    ),
                    child: const Text(
                      'Đăng ký',
                      style: TextStyle(
                        color: AppColors.lime,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.lime,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Khung báo lỗi màu đỏ dưới form.
class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.coral.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.coral.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.coral),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AppColors.border)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('hoặc', style: TextStyle(color: AppColors.textSecondary)),
        ),
        Expanded(child: Divider(color: AppColors.border)),
      ],
    );
  }
}

/// Các hàm kiểm tra dữ liệu nhập dùng chung.
class Validators {
  Validators._();

  static String? email(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Vui lòng nhập email';
    final ok = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(value);
    return ok ? null : 'Email không hợp lệ';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Vui lòng nhập mật khẩu';
    if (v.length < 8) return 'Mật khẩu tối thiểu 8 ký tự';
    return null;
  }

  static String? notEmpty(String? v, String field) =>
      (v == null || v.trim().isEmpty) ? 'Vui lòng nhập $field' : null;
}
