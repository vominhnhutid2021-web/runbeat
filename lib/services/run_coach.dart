import '../app_state.dart';
import '../utils/formatters.dart';
import 'route_guide.dart';
import 'voice_service.dart';

/// "Huấn luyện viên" giọng nói khi chạy: báo mỗi km, chỉ dẫn rẽ,
/// cảnh báo lệch cung đường, báo hoàn thành.
class RunCoach {
  RunCoach({this.guide, this.routeName});

  final RouteGuide? guide;
  final String? routeName;

  final _voice = VoiceService.instance;

  int _lastKm = 0;
  RouteTurn? _farAnnounced; // đã báo "200 m nữa..."
  RouteTurn? _nearAnnounced; // đã báo "Rẽ ... " ngay tại chỗ rẽ
  int _offCount = 0;
  bool _offAnnounced = false;
  DateTime? _lastOffSpeak;
  bool _finishAnnounced = false;

  void onStart() {
    if (guide != null) {
      _voice.speak(
        'Bắt đầu chạy theo cung đường $routeName, '
        'dài ${_kmWords(guide!.total)}.',
      );
    } else {
      _voice.speak('Bắt đầu chạy. Chúc bạn chạy tốt!');
    }
  }

  void onPause() => _voice.speak('Đã tạm dừng.');
  void onResume() => _voice.speak('Tiếp tục chạy.');

  void onFinish(double distance, Duration elapsed) {
    _voice.speak(
      'Hoàn thành buổi chạy. ${_kmWords(distance)} '
      'trong ${_durationWords(elapsed)}.',
    );
  }

  /// Gọi mỗi khi có vị trí mới.
  void onUpdate({
    required double distance,
    required double? avgPace,
    GuideState? state,
  }) {
    // ---- Báo mỗi km ----
    final km = (distance / 1000).floor();
    if (km > _lastKm) {
      _lastKm = km;
      if (AppState.instance.kmAnnouncements) {
        _voice.speak('$km ki lô mét. Pace trung bình ${_paceWords(avgPace)}.');
        return; // ưu tiên câu này, các câu khác để lần cập nhật sau
      }
    }

    final s = state;
    if (s == null) return;

    // ---- Hoàn thành cung đường ----
    if (s.finished) {
      if (!_finishAnnounced) {
        _finishAnnounced = true;
        _voice.speak('Bạn đã hoàn thành cung đường $routeName. Làm tốt lắm!');
      }
      return;
    }

    // ---- Lệch đường (cần 3 lần liên tiếp để tránh báo nhầm do nhiễu GPS) ----
    if (s.offRoute) {
      _offCount++;
      final now = DateTime.now();
      final canRepeat = _lastOffSpeak == null ||
          now.difference(_lastOffSpeak!) > const Duration(seconds: 30);
      if (_offCount >= 3 && canRepeat) {
        _offAnnounced = true;
        _lastOffSpeak = now;
        _voice.speak(
          'Bạn đang đi lệch khỏi cung đường, '
          'cách khoảng ${_round10(s.distanceToRoute)} mét.',
        );
      }
      return;
    }
    if (_offAnnounced) _voice.speak('Bạn đã quay lại cung đường.');
    _offAnnounced = false;
    _offCount = 0;

    // ---- Chỉ dẫn rẽ ----
    final turn = s.nextTurn;
    final d = s.distanceToTurn;
    if (turn == null || d == null) return;

    if (d <= 35 && !identical(_nearAnnounced, turn)) {
      _nearAnnounced = turn;
      _farAnnounced = turn;
      _voice.speak(turn.direction.text);
    } else if (d <= 200 && d > 60 && !identical(_farAnnounced, turn)) {
      _farAnnounced = turn;
      final meters = d >= 150 ? 200 : _round10(d);
      _voice.speak('$meters mét nữa, ${turn.direction.text.toLowerCase()}.');
    }
  }

  // ---- Đổi số thành câu dễ nghe ----

  static int _round10(double m) => (m / 10).round() * 10;

  static String _kmWords(double meters) {
    if (meters < 1000) return '${_round10(meters)} mét';
    return '${Fmt.km(meters, decimals: 1)} ki lô mét';
  }

  static String _paceWords(double? secPerKm) {
    if (secPerKm == null || secPerKm.isInfinite || secPerKm.isNaN) {
      return 'chưa xác định';
    }
    final total = secPerKm.round();
    final m = total ~/ 60;
    final s = total % 60;
    return s == 0 ? '$m phút' : '$m phút $s giây';
  }

  static String _durationWords(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    final parts = <String>[
      if (h > 0) '$h giờ',
      if (m > 0) '$m phút',
      if (h == 0 && s > 0) '$s giây',
    ];
    return parts.isEmpty ? '0 giây' : parts.join(' ');
  }
}
