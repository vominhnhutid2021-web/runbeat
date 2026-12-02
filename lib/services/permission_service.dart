import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../theme/app_colors.dart';

/// Gom việc xin quyền Android vào một chỗ.
class PermissionService {
  PermissionService._();

  static Future<bool> isLocationGranted() async =>
      (await Permission.locationWhenInUse.status).isGranted;

  /// Xin quyền theo khóa dùng ở màn "Cấp quyền".
  /// Trả về true nếu đã được cấp.
  static Future<bool> requestByKey(BuildContext context, String key) async {
    final permission = switch (key) {
      'location' => Permission.locationWhenInUse,
      'activity' => Permission.activityRecognition,
      'notification' => Permission.notification,
      _ => null,
    };
    if (permission == null) return false;

    var status = await permission.request();
    if (status.isPermanentlyDenied && context.mounted) {
      await _askOpenSettings(context);
      status = await permission.status;
    }
    return status.isGranted;
  }

  static Future<Map<String, bool>> currentStatuses() async => {
        'location': (await Permission.locationWhenInUse.status).isGranted,
        'activity': (await Permission.activityRecognition.status).isGranted,
        'notification': (await Permission.notification.status).isGranted,
      };

  /// Đảm bảo có thể ghi GPS: bật dịch vụ vị trí + được cấp quyền.
  /// Đồng thời xin quyền thông báo để hiện thông báo "đang ghi buổi chạy".
  static Future<bool> ensureLocationReady(BuildContext context) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!context.mounted) return false;
      final open = await _confirm(
        context,
        title: 'Vị trí đang tắt',
        message: 'Hãy bật Vị trí (GPS) để RunBeat ghi lộ trình chạy.',
        okText: 'Mở cài đặt',
      );
      if (open) await Geolocator.openLocationSettings();
      return false;
    }

    if (!context.mounted) return false;
    final granted = await requestByKey(context, 'location');
    if (!granted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Cần quyền vị trí để ghi buổi chạy.'),
        ));
      }
      return false;
    }

    // Không bắt buộc, nhưng cần trên Android 13+ để hiện thông báo chạy nền.
    await Permission.notification.request();
    return true;
  }

  static Future<void> _askOpenSettings(BuildContext context) async {
    final open = await _confirm(
      context,
      title: 'Quyền đã bị từ chối',
      message:
          'Bạn đã chặn quyền này. Mở Cài đặt ứng dụng để cấp lại quyền cho RunBeat.',
      okText: 'Mở cài đặt',
    );
    if (open) await openAppSettings();
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String okText,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Để sau',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(okText, style: const TextStyle(color: AppColors.lime)),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
