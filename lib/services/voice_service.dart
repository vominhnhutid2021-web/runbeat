import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../app_state.dart';

/// Đọc thông báo bằng giọng nói (Text-to-Speech có sẵn của Android).
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  /// Máy có giọng tiếng Việt không (nếu không sẽ đọc bằng giọng mặc định).
  bool hasVietnamese = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      final available = await _tts.isLanguageAvailable('vi-VN');
      hasVietnamese = available == true;
      if (hasVietnamese) await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(0.5); // 0.5 là tốc độ nói bình thường trên Android
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _ready = true;
    } catch (e) {
      debugPrint('Không khởi tạo được giọng nói: $e');
    }
  }

  /// Đọc [text]. Câu mới sẽ cắt ngang câu đang đọc dở.
  Future<void> speak(String text, {bool force = false}) async {
    if (!force && !AppState.instance.voiceEnabled) return;
    await init();
    if (!_ready) return;
    try {
      // focus: true → tạm giảm âm lượng nhạc đang phát trong lúc đọc
      await _tts.speak(text, focus: true);
    } catch (e) {
      debugPrint('Lỗi đọc: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
