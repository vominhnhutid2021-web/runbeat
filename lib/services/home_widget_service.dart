import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app_state.dart';
import '../utils/formatters.dart';
import 'achievements.dart';
import 'run_history.dart';
import 'step_service.dart';

/// Gửi số liệu sang widget màn hình chính (Android) qua kênh "runbeat/widget".
///
/// Widget tự lưu số liệu, nên tắt app vẫn hiện số bước gần nhất. Sang ngày
/// mới mà chưa mở app thì widget tự về 0 và nhắc "Mở app để cập nhật".
class HomeWidgetService {
  HomeWidgetService._();

  static const _channel = MethodChannel('runbeat/widget');

  /// Tab cần mở khi người dùng bấm widget (0 = Trang chủ, 1 = Chạy).
  /// MainShell lắng nghe rồi đặt lại về null.
  static final openTab = ValueNotifier<int?>(null);

  static Timer? _debounce;
  static String? _lastSent;
  static AppLifecycleListener? _lifecycle;

  static Future<void> init() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openTab') openTab.value = call.arguments as int?;
    });

    // Bật app từ widget → hỏi xem cần mở tab nào
    try {
      final tab = await _channel.invokeMethod<int>('takeLaunchTab');
      if (tab != null) openTab.value = tab;
    } catch (_) {}

    for (final l in <Listenable>[
      StepService.instance,
      AppState.instance,
      RunHistory.instance,
      ChallengeService.instance,
    ]) {
      l.addListener(_schedule);
    }
    // Rời app (về màn hình chính) → cập nhật ngay để widget mới nhất
    _lifecycle = AppLifecycleListener(onPause: () => push(force: true));
    push(force: true);
  }

  /// Gom nhiều thay đổi liên tiếp (mỗi bước chân) thành một lần gửi.
  static void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), push);
  }

  static Future<void> push({bool force = false}) async {
    final now = DateTime.now();
    final data = <String, Object>{
      'steps': StepService.instance.today,
      'goal': AppState.instance.dailyStepGoal,
      'monthKm': Fmt.km(RunHistory.instance.distanceThisMonth, decimals: 1),
      'streak': ChallengeService.instance.currentStreak,
      'date': '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}',
    };
    final key = jsonEncode(data);
    if (!force && key == _lastSent) return; // không có gì mới
    _lastSent = key;
    try {
      await _channel.invokeMethod('update', {
        ...data,
        'updated': Fmt.time(now),
      });
    } catch (e) {
      debugPrint('Không cập nhật được widget: $e');
    }
  }

  /// Giữ tham chiếu để listener không bị thu hồi.
  static AppLifecycleListener? get lifecycle => _lifecycle;
}
