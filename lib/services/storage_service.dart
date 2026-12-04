import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import '../models/saved_route.dart';
import 'achievements.dart';
import 'health_log.dart';
import 'route_store.dart';
import 'run_history.dart';
import 'step_service.dart';
import 'training_plan.dart';

/// Lưu dữ liệu xuống máy bằng shared_preferences (dạng JSON).
///
/// Gọi [init] một lần trước runApp: nạp dữ liệu cũ rồi tự động lưu lại mỗi khi
/// hồ sơ, lịch sử chạy hoặc bước chân thay đổi.
class StorageService {
  StorageService._();

  static const _kProfile = 'profile_v1';
  static const _kRuns = 'runs_v1';
  static const _kSteps = 'steps_v1';
  static const _kRoutes = 'routes_v1';
  static const _kHealth = 'health_v1';
  static const _kChallenges = 'challenges_v1';
  static const _kPlan = 'plan_v1';

  static late SharedPreferences _prefs;
  static final Map<String, Timer> _debounce = {};

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    _load(_kProfile, (j) => AppState.instance.loadJson(j as Map<String, dynamic>));
    _load(_kRuns, (j) {
      final runs = (j as List)
          .map((r) => RunSession.fromJson(r as Map<String, dynamic>))
          .toList();
      RunHistory.instance.load(runs);
    });
    _load(_kSteps, (j) => StepService.instance.loadJson(j as Map<String, dynamic>));
    _load(_kChallenges,
        (j) => ChallengeService.instance.loadJson(j as Map<String, dynamic>));
    _load(_kHealth,
        (j) => HealthLog.instance.loadJson(j as Map<String, dynamic>));
    _load(_kRoutes, (j) {
      RouteStore.instance.load((j as List)
          .map((r) => SavedRoute.fromJson(r as Map<String, dynamic>))
          .toList());
    });

    _load(_kPlan, (j) =>
        TrainingPlanService.instance.loadJson(j as Map<String, dynamic>));

    // Lần đầu có tính năng huy chương: không chúc mừng dồn các huy chương cũ
    ChallengeService.instance.markAllSeenIfFirstTime();

    // Tự lưu khi có thay đổi
    AppState.instance.addListener(
        () => _save(_kProfile, () => AppState.instance.toJson()));
    RunHistory.instance.addListener(() => _save(
        _kRuns,
        () => RunHistory.instance.allOldestFirst
            .map((r) => r.toJson())
            .toList()));
    StepService.instance.addListener(
        () => _save(_kSteps, () => StepService.instance.toJson()));
    ChallengeService.instance.addListener(() =>
        _save(_kChallenges, () => ChallengeService.instance.toJson()));
    HealthLog.instance.addListener(
        () => _save(_kHealth, () => HealthLog.instance.toJson()));
    TrainingPlanService.instance.addListener(
        () => _save(_kPlan, () => TrainingPlanService.instance.toJson()));
    RouteStore.instance.addListener(() => _save(_kRoutes,
        () => RouteStore.instance.routes.map((r) => r.toJson()).toList()));
  }

  static void _load(String key, void Function(Object json) apply) {
    final raw = _prefs.getString(key);
    if (raw == null) return;
    try {
      apply(jsonDecode(raw) as Object);
    } catch (e) {
      // Dữ liệu hỏng → bỏ qua, không để app bị crash
      debugPrint('Không đọc được $key: $e');
    }
  }

  /// Gom nhiều thay đổi liên tiếp, chỉ ghi sau 800 ms.
  static void _save(String key, Object Function() build) {
    _debounce[key]?.cancel();
    _debounce[key] = Timer(const Duration(milliseconds: 800), () {
      _prefs.setString(key, jsonEncode(build()));
    });
  }

  /// Xóa toàn bộ dữ liệu (dùng ở Hồ sơ).
  static Future<void> clearAll() async {
    for (final t in _debounce.values) {
      t.cancel();
    }
    await _prefs.clear();
  }
}
