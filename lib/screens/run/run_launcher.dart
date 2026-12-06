import 'package:flutter/material.dart';

import '../../models/saved_route.dart';
import '../../services/ghost_runner.dart';
import '../../services/interval_workout.dart';
import '../../services/permission_service.dart';
import '../../services/run_tracker.dart';
import '../../services/voice_service.dart';
import 'active_run_screen.dart';

/// Bắt đầu một buổi chạy (tự do hoặc theo cung đường) rồi mở màn Đang chạy.
/// Dùng chung cho tab Chạy và màn chi tiết cung đường.
Future<void> launchRun(
  BuildContext context, {
  required bool demo,
  int speed = 1,
  SavedRoute? route,
  GhostRunner? ghost,
  IntervalWorkout? interval,
}) async {
  if (!demo) {
    final ok = await PermissionService.ensureLocationReady(context);
    if (!ok) return;
  }
  await VoiceService.instance.init();
  final ic = IntervalController.instance;
  if (ic.active) ic.clear();
  await RunTracker.instance
      .start(simulate: demo, simSpeed: speed, route: route, ghost: ghost);
  // Bài biến tốc: bắt đầu hướng dẫn từng đoạn
  if (interval != null) ic.start(interval);
  if (!context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ActiveRunScreen()),
  );
}
