import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Điều khiển nhạc đang phát bởi app khác (Spotify, YouTube Music, Zing MP3...).
/// Phần Android nằm ở android/app/src/main/kotlin/.../MusicChannel.kt.
class MusicService extends ChangeNotifier {
  MusicService._();
  static final MusicService instance = MusicService._();

  static const _channel = MethodChannel('runbeat/music');

  /// Đã bật "Quyền truy cập thông báo" → biết tên bài, ca sĩ.
  bool hasAccess = false;
  bool playing = false;
  String? title;
  String? artist;
  String? app;

  Timer? _poll;
  int _watchers = 0;

  bool get hasTrack => title != null && title!.isNotEmpty;

  /// Bắt đầu cập nhật thông tin bài hát mỗi 2 giây (gọi khi mở màn có nhạc).
  void watch() {
    _watchers++;
    if (_poll != null) return;
    refresh();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => refresh());
  }

  /// Ngừng cập nhật khi không còn màn nào cần.
  void unwatch() {
    _watchers = (_watchers - 1).clamp(0, 1 << 20);
    if (_watchers == 0) {
      _poll?.cancel();
      _poll = null;
    }
  }

  Future<void> refresh() async {
    try {
      hasAccess = await _channel.invokeMethod<bool>('hasAccess') ?? false;
      final info = await _channel.invokeMapMethod<String, dynamic>('nowPlaying');
      playing = info?['playing'] as bool? ?? false;
      if (info?['known'] == true) {
        title = info?['title'] as String?;
        artist = info?['artist'] as String?;
        app = info?['app'] as String?;
      } else {
        title = artist = app = null;
      }
      notifyListeners();
    } on MissingPluginException {
      // Chưa chép MusicChannel.kt vào project Android → bỏ qua
    } catch (e) {
      debugPrint('Lỗi đọc nhạc: $e');
    }
  }

  Future<void> playPause() => _command('play_pause');
  Future<void> next() => _command('next');
  Future<void> previous() => _command('previous');

  Future<void> _command(String action) async {
    try {
      await _channel.invokeMethod('command', action);
      // Đợi app nhạc phản hồi rồi cập nhật lại
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await refresh();
    } catch (e) {
      debugPrint('Lỗi điều khiển nhạc: $e');
    }
  }

  Future<void> openAccessSettings() async {
    try {
      await _channel.invokeMethod('openAccessSettings');
    } catch (e) {
      debugPrint('Không mở được cài đặt: $e');
    }
  }
}
