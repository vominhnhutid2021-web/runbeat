import '../app_state.dart';
import '../utils/formatters.dart';
import 'ghost_runner.dart';
import 'route_guide.dart';
import 'voice_service.dart';

/// "Huấn luyện viên" giọng nói khi chạy: báo mỗi km, chỉ dẫn rẽ,
/// cảnh báo lệch cung đường, báo hoàn thành.
class RunCoach {
  RunCoach({this.guide, this.routeName, this.ghost});

  final RouteGuide? guide;
  final String? routeName;

  /// Đua với chính mình (lần chạy cũ trên cùng cung đường).
  final GhostRunner? ghost;
  int _ghostStep = 0; // đã báo khoảng cách đến mốc 250 m + 500 m × k nào
  int _leadSign = 0; // 1 = đang dẫn, -1 = đang bị dẫn
  DateTime? _lastLeadSpeak;
  bool _ghostFinishedSaid = false;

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
      final g = ghost;
      _voice.speak(
        'Bắt đầu chạy theo cung đường $routeName, '
        'dài ${_kmWords(guide!.total)}.'
        '${g == null ? '' : ' Đua với ${g.label} của bạn: '
            '${_durationWords(Duration(seconds: g.totalSeconds.round()))}. Cố lên!'}',
      );
    } else {
      _voice.speak('Bắt đầu chạy. Chúc bạn chạy tốt!');
    }
  }

  void onPause() => _voice.speak('Đã tạm dừng.');
  void onResume() => _voice.speak('Tiếp tục chạy.');

  void onFinish(double distance, Duration elapsed, {int? ghostDelta}) {
    final g = ghost;
    var extra = '';
    if (g != null && ghostDelta != null) {
      if (ghostDelta > 0) {
        extra = ' Bạn nhanh hơn ${g.label} '
            '${_durationWords(Duration(seconds: ghostDelta))}. '
            '${g.label == 'kỷ lục' ? 'Kỷ lục mới!' : 'Tuyệt vời!'}';
      } else if (ghostDelta < 0) {
        extra = ' Chậm hơn ${g.label} '
            '${_durationWords(Duration(seconds: -ghostDelta))}. Lần sau sẽ tốt hơn!';
      } else {
        extra = ' Bằng đúng ${g.label}!';
      }
    }
    _voice.speak(
      'Hoàn thành buổi chạy. ${_kmWords(distance)} '
      'trong ${_durationWords(elapsed)}.$extra',
    );
  }

  /// Gọi mỗi khi có vị trí mới.
  void onUpdate({
    required double distance,
    required double? avgPace,
    GuideState? state,
    Duration elapsed = Duration.zero,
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
    if (turn == null || d == null) {
      _ghostUpdate(distance, elapsed);
      return;
    }

    if (d <= 35 && !identical(_nearAnnounced, turn)) {
      _nearAnnounced = turn;
      _farAnnounced = turn;
      _voice.speak(turn.direction.text);
    } else if (d <= 200 && d > 60 && !identical(_farAnnounced, turn)) {
      _farAnnounced = turn;
      final meters = d >= 150 ? 200 : _round10(d);
      _voice.speak('$meters mét nữa, ${turn.direction.text.toLowerCase()}.');
    } else if (d > 250) {
      // không sắp rẽ → có thể báo tình hình đua với bóng ma
      _ghostUpdate(distance, elapsed);
    }
  }

  /// Báo khoảng cách với bóng ma: ở các mốc 250 m, 750 m, 1250 m...
  /// (lệch với mốc km để không nói chồng), và khi vượt lên / bị vượt.
  void _ghostUpdate(double distance, Duration elapsed) {
    final g = ghost;
    if (g == null || distance < 150) return;
    final gap = g.gapMeters(distance, elapsed);
    final label = g.label;

    // Bóng ma đã về đích mà mình chưa tới
    if (g.finishedAt(elapsed) && !_ghostFinishedSaid) {
      _ghostFinishedSaid = true;
      if (gap < 0) {
        _voice.speak('${_cap(label)} đã về đích ở thời điểm này. '
            'Còn ${_round10(-gap)} mét, cố lên!');
        return;
      }
    }

    // Đổi người dẫn đầu (cần chênh hơn 10 m để tránh báo liên tục)
    final sign = gap > 10 ? 1 : (gap < -10 ? -1 : _leadSign);
    final now = DateTime.now();
    final canLead = _lastLeadSpeak == null ||
        now.difference(_lastLeadSpeak!) > const Duration(seconds: 40);
    if (sign != _leadSign && _leadSign != 0 && canLead) {
      _leadSign = sign;
      _lastLeadSpeak = now;
      _voice.speak(sign > 0
          ? 'Bạn vừa vượt lên trước $label!'
          : '${_cap(label)} vừa vượt lên trước bạn. Tăng tốc nào!');
      return;
    }
    _leadSign = sign;

    // Báo định kỳ
    final step = ((distance - 250) / 500).floor() + 1;
    if (distance >= 250 && step > _ghostStep) {
      _ghostStep = step;
      final m = _round10(gap.abs());
      if (m < 10) {
        _voice.speak('Bạn đang ngang bằng $label.');
      } else if (gap > 0) {
        _voice.speak('Bạn đang nhanh hơn $label $m mét.');
      } else {
        _voice.speak('Bạn đang chậm hơn $label $m mét. Cố lên!');
      }
    }
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
