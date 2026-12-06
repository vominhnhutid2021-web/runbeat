import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../utils/formatters.dart';
import 'heart_rate.dart';
import 'interval_workout.dart';
import 'route_guide.dart';
import 'run_tracker.dart';

/// Thông báo "đang chạy" hiện trên màn hình khóa và thanh thông báo:
/// đồng hồ chạy, km, pace, nhịp tim, chỉ dẫn rẽ — tự cập nhật vài giây một lần.
class LiveRunNotification {
  LiveRunNotification._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool _listening = false;

  /// Dùng CÙNG ID và kênh với thông báo chạy nền mà thư viện geolocator tạo ra,
  /// để thay nội dung thông báo đó thay vì hiện thêm một thông báo thứ hai.
  /// (Nếu ID khác ở phiên bản geolocator sau này thì chỉ là hiện 2 thông báo.)
  static const _id = 75415;

  /// Kênh riêng mức "mặc định" (không âm thanh, không rung).
  /// Kênh của geolocator là mức "thấp" → Android/MIUI coi là thông báo im lặng
  /// và GIẤU khỏi màn hình khóa. Mức độ của kênh không đổi được sau khi tạo,
  /// nên phải dùng kênh mới.
  static const _channelId = 'runbeat_live_run';
  static const _channelName = 'Buổi chạy đang ghi';

  static DateTime? _lastShown;
  static RunStatus? _lastStatus;

  /// Gọi một lần lúc mở app.
  static Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_runbeat'),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Không khởi tạo được thông báo: $e');
    }
    if (!_listening) {
      _listening = true;
      RunTracker.instance.addListener(_onTrackerChanged);
    }
  }

  static void _onTrackerChanged() {
    final t = RunTracker.instance;
    if (t.status == RunStatus.idle) {
      if (_lastStatus != null && _lastStatus != RunStatus.idle) _cancel();
      _lastStatus = t.status;
      return;
    }
    // Cập nhật ngay khi đổi trạng thái (chạy ↔ tạm dừng), còn lại 5 giây/lần
    final now = DateTime.now();
    final statusChanged = t.status != _lastStatus;
    if (!statusChanged &&
        _lastShown != null &&
        now.difference(_lastShown!) < const Duration(seconds: 5)) {
      return;
    }
    _lastShown = now;
    _lastStatus = t.status;
    _show(t);
  }

  static Future<void> _show(RunTracker t) async {
    if (!_ready) return;
    final running = t.status == RunStatus.running;
    final km = Fmt.km(t.distance);
    final pace = Fmt.pace(t.currentPace ?? t.avgPace);

    final title = running
        ? '🏃 Đang chạy · $km km'
        : '⏸ Tạm dừng · $km km · ${Fmt.duration(t.elapsed)}';

    final parts = <String>['Pace $pace /km'];
    final hr = t.heartRate;
    if (hr != null) {
      parts.add('❤ $hr bpm · Z${HeartZones.zoneOf(hr)}');
    }
    var body = parts.join(' · ');
    // Bài biến tốc: đoạn hiện tại lên đầu
    final ic = IntervalController.instance;
    final st = ic.step;
    if (ic.active && st != null) {
      final left = st.byDistance
          ? '${ic.remaining.round()} m'
          : Fmt.duration(Duration(seconds: ic.remaining.ceil()));
      final rep = st.rep > 0 ? ' ${st.rep}/${ic.totalReps}' : '';
      body = '⚡ ${st.kind.label}$rep · còn $left · $body';
    }
    final g = t.guideState;
    if (g != null) {
      if (g.finished) {
        body = 'Đã tới đích! · $body';
      } else if (g.offRoute) {
        body = '⚠ Lệch cung đường · $body';
      } else if (g.nextTurn != null && g.distanceToTurn != null) {
        final d = (g.distanceToTurn! / 10).round() * 10;
        body = '${g.nextTurn!.direction.text} sau $d m · $body';
      }
    }

    // Đồng hồ trên thông báo tự chạy từng giây (không cần cập nhật liên tục):
    // đặt mốc bắt đầu = bây giờ − thời gian đã chạy.
    final startMs =
        DateTime.now().millisecondsSinceEpoch - t.elapsed.inMilliseconds;

    final details = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Thời gian, quãng đường, pace khi đang chạy',
      // mức mặc định để được hiện trên màn hình khóa,
      // nhưng tắt âm thanh và rung, chỉ "báo" một lần lúc bắt đầu
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      playSound: false,
      enableVibration: false,
      ongoing: true, // không vuốt xóa được khi đang chạy
      autoCancel: false,
      onlyAlertOnce: true,
      showWhen: running,
      usesChronometer: running,
      when: running ? startMs : null,
      visibility: NotificationVisibility.public, // hiện đủ nội dung trên màn hình khóa
      icon: 'ic_stat_runbeat',
      color: const Color(0xFFC1F23A),
    );

    try {
      await _plugin.show(
        id: _id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(android: details),
      );
    } catch (e) {
      debugPrint('Không hiện được thông báo: $e');
    }
  }

  static Future<void> _cancel() async {
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }
}
