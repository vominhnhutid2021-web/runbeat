import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'screens/main/main_shell.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'services/auth_service.dart';
import 'services/cloud_sync.dart';
import 'services/friends_service.dart';
import 'services/live_run_notification.dart';
import 'services/storage_service.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase đọc cấu hình từ android/app/google-services.json
  await Firebase.initializeApp();
  // Nạp hồ sơ, lịch sử chạy, bước chân đã lưu trên máy
  await StorageService.init();
  // Còn phiên đăng nhập cũ → giữ đăng nhập; bật đồng bộ lên mây
  AuthService.restoreSession();
  CloudSync.instance.startListening();
  FriendsService.instance.startListening();
  // Thông báo "đang chạy" trên màn hình khóa
  await LiveRunNotification.init();

  // Thanh trạng thái chữ sáng trên nền tối
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.background,
  ));
  runApp(const RunBeatApp());
}

class RunBeatApp extends StatelessWidget {
  const RunBeatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RunBeat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      // Đã đi qua màn mở đầu thì vào thẳng trang chủ
      home: AppState.instance.onboarded
          ? const MainShell()
          : const WelcomeScreen(),
    );
  }
}
