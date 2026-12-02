import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import 'run_history.dart';

enum RunStatus { idle, running, paused }

/// Chất lượng tín hiệu GPS để hiển thị cho người dùng.
enum GpsQuality { searching, good, fair, weak, demo }

/// Bộ ghi buổi chạy.
///
/// - Chế độ thật: nhận vị trí từ GPS qua geolocator. Khi chạy, geolocator
///   bật "foreground service" kèm thông báo, nên app vẫn ghi khi tắt màn hình.
/// - Chế độ demo: tự sinh vị trí chạy vòng quanh công viên Tao Đàn,
///   dùng để thử trên máy ảo hoặc khi thuyết trình trên lớp.
class RunTracker extends ChangeNotifier {
  RunTracker._();
  static final RunTracker instance = RunTracker._();

  // ---- Trạng thái công khai ----
  RunStatus status = RunStatus.idle;
  bool simulate = false;

  /// Tốc độ tua của chế độ demo (1 = thời gian thực, 10 = nhanh gấp 10).
  int simSpeed = 1;

  DateTime? startTime;
  Duration elapsed = Duration.zero;
  double distance = 0; // mét
  final List<TrackPoint> points = [];
  final List<Duration> splits = [];

  LatLng? current;
  double? accuracy;
  String? error;

  // ---- Nội bộ ----
  final Stopwatch _stopwatch = Stopwatch();
  StreamSubscription<Position>? _gpsSub;
  Timer? _ticker;
  int _segment = 0;
  bool _startNewSegment = false;
  Duration _lastSplitAt = Duration.zero;

  /// Bỏ qua điểm GPS sai số lớn hơn mức này (mét).
  static const _maxAccuracy = 25.0;

  /// Bỏ qua "bước nhảy" GPS nhanh hơn 12 m/s (~43 km/h) — không thể là chạy bộ.
  static const _maxSpeed = 12.0;

  bool get isActive => status != RunStatus.idle;

  GpsQuality get gpsQuality {
    if (simulate) return GpsQuality.demo;
    final a = accuracy;
    if (a == null) return GpsQuality.searching;
    if (a <= 10) return GpsQuality.good;
    if (a <= _maxAccuracy) return GpsQuality.fair;
    return GpsQuality.weak;
  }

  /// Pace trung bình (giây/km)
  double? get avgPace =>
      distance < 50 ? null : elapsed.inSeconds / (distance / 1000);

  /// Pace hiện tại — tính trên 30 giây gần nhất.
  double? get currentPace {
    if (points.length < 2) return null;
    final last = points.last;
    final windowStart = last.elapsed - const Duration(seconds: 30);
    TrackPoint first = last;
    for (var i = points.length - 1; i >= 0; i--) {
      final p = points[i];
      if (p.segment != last.segment || p.elapsed < windowStart) break;
      first = p;
    }
    final dd = last.distance - first.distance;
    final dt = (last.elapsed - first.elapsed).inMilliseconds / 1000;
    if (dd < 10 || dt <= 0) return null;
    return dt / (dd / 1000);
  }

  // =================== Điều khiển ===================

  Future<void> start({required bool simulate, int simSpeed = 1}) async {
    _reset();
    this.simulate = simulate;
    this.simSpeed = simSpeed;
    startTime = DateTime.now();
    status = RunStatus.running;

    if (simulate) {
      _startSimulation();
    } else {
      _startGps();
      _stopwatch
        ..reset()
        ..start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        elapsed = _stopwatch.elapsed;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void pause() {
    if (status != RunStatus.running) return;
    status = RunStatus.paused;
    _stopwatch.stop();
    _startNewSegment = true;
    notifyListeners();
  }

  void resume() {
    if (status != RunStatus.paused) return;
    status = RunStatus.running;
    if (!simulate) _stopwatch.start();
    notifyListeners();
  }

  /// Kết thúc và lưu. Trả về null nếu buổi chạy quá ngắn để lưu.
  RunSession? finish() {
    if (!simulate) elapsed = _stopwatch.elapsed;
    _stopAll();

    RunSession? session;
    if (points.length >= 2 && distance >= 20) {
      final weight = AppState.instance.weightKg ?? 65;
      session = RunSession(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        startTime: startTime ?? DateTime.now(),
        duration: elapsed,
        distance: distance,
        points: List.of(points),
        splits: List.of(splits),
        // Công thức gần đúng: ~1 kcal / kg / km khi chạy bộ
        calories: (weight * distance / 1000).round(),
        simulated: simulate,
      );
      RunHistory.instance.add(session);
    }
    status = RunStatus.idle;
    notifyListeners();
    return session;
  }

  /// Hủy, không lưu.
  void discard() {
    _stopAll();
    _reset();
    notifyListeners();
  }

  // =================== GPS thật ===================

  void _startGps() {
    final settings = AndroidSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 3,
      intervalDuration: const Duration(seconds: 1),
      // Có cấu hình này thì geolocator chạy dạng foreground service,
      // nên vẫn nhận vị trí khi tắt màn hình.
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'RunBeat đang ghi buổi chạy',
        notificationText: 'Lộ trình vẫn được ghi khi bạn tắt màn hình.',
        enableWakeLock: true,
        setOngoing: true,
      ),
    );

    _gpsSub = Geolocator.getPositionStream(locationSettings: settings).listen(
      (p) {
        error = null;
        accuracy = p.accuracy;
        current = LatLng(p.latitude, p.longitude);
        if (status == RunStatus.running && p.accuracy <= _maxAccuracy) {
          elapsed = _stopwatch.elapsed;
          _addPoint(current!);
        }
        notifyListeners();
      },
      onError: (Object e) {
        error = 'Lỗi GPS: $e';
        notifyListeners();
      },
    );
  }

  // =================== Chế độ demo ===================

  /// Vòng quanh công viên Tao Đàn (Q.1, TP.HCM) — khoảng 1,2 km/vòng.
  static const demoRoute = [
    LatLng(10.77805, 106.69115),
    LatLng(10.77680, 106.69365),
    LatLng(10.77410, 106.69225),
    LatLng(10.77545, 106.68975),
    LatLng(10.77805, 106.69115),
  ];

  int _simLeg = 0; // đang đi trên cạnh thứ mấy
  double _simLegProgress = 0; // mét đã đi trên cạnh đó
  int _simTick = 0;
  final _rand = math.Random();

  void _startSimulation() {
    _simLeg = 0;
    _simLegProgress = 0;
    _simTick = 0;
    current = demoRoute.first;
    accuracy = 5;
    _addPoint(current!);

    final interval = Duration(milliseconds: (1000 / simSpeed).round());
    _ticker = Timer.periodic(interval, (_) => _simStep());
  }

  void _simStep() {
    if (status != RunStatus.running) return;
    _simTick++;
    elapsed += const Duration(seconds: 1);

    // Tốc độ dao động 2,4–3,6 m/s (pace ~4:40 → 7:00) để heatmap có màu.
    final speed = 3.0 + 0.6 * math.sin(_simTick / 45) +
        (_rand.nextDouble() - 0.5) * 0.3;
    var remaining = speed;

    // Đi tiếp trên tuyến, có thể vượt sang cạnh kế tiếp.
    while (remaining > 0) {
      final a = demoRoute[_simLeg];
      final b = demoRoute[(_simLeg + 1) % demoRoute.length];
      final legLength = Geolocator.distanceBetween(
          a.latitude, a.longitude, b.latitude, b.longitude);
      final left = legLength - _simLegProgress;
      if (remaining < left) {
        _simLegProgress += remaining;
        remaining = 0;
      } else {
        remaining -= left;
        _simLeg = (_simLeg + 1) % (demoRoute.length - 1);
        _simLegProgress = 0;
      }
    }

    final a = demoRoute[_simLeg];
    final b = demoRoute[_simLeg + 1];
    final legLength = Geolocator.distanceBetween(
        a.latitude, a.longitude, b.latitude, b.longitude);
    final t = legLength == 0 ? 0.0 : _simLegProgress / legLength;
    // Thêm nhiễu nhỏ ~1 m cho giống GPS thật
    double jitter() => (_rand.nextDouble() - 0.5) * 0.00001;
    current = LatLng(
      a.latitude + (b.latitude - a.latitude) * t + jitter(),
      a.longitude + (b.longitude - a.longitude) * t + jitter(),
    );
    _addPoint(current!);
    notifyListeners();
  }

  // =================== Xử lý điểm ===================

  void _addPoint(LatLng pos) {
    if (points.isEmpty || _startNewSegment) {
      if (_startNewSegment) _segment++;
      _startNewSegment = false;
      points.add(TrackPoint(
        position: pos,
        elapsed: elapsed,
        distance: distance,
        segment: _segment,
        speed: 0,
      ));
      return;
    }

    final last = points.last;
    final d = Geolocator.distanceBetween(
      last.position.latitude,
      last.position.longitude,
      pos.latitude,
      pos.longitude,
    );
    if (d < 1) return; // đứng yên / nhiễu

    var dt = (elapsed - last.elapsed).inMilliseconds / 1000;
    if (dt <= 0) dt = 1;
    final speed = d / dt;
    if (speed > _maxSpeed) return; // GPS nhảy

    final before = distance;
    distance += d;
    points.add(TrackPoint(
      position: pos,
      elapsed: elapsed,
      distance: distance,
      segment: _segment,
      speed: speed,
    ));

    // Ghi nhận mỗi khi vượt qua mốc 1 km (nội suy thời điểm chính xác)
    while (distance >= (splits.length + 1) * 1000) {
      final target = (splits.length + 1) * 1000.0;
      final ratio = (target - before) / d;
      final crossAt = last.elapsed +
          Duration(milliseconds: (dt * 1000 * ratio).round());
      splits.add(crossAt - _lastSplitAt);
      _lastSplitAt = crossAt;
    }
  }

  void _stopAll() {
    _gpsSub?.cancel(); // hủy stream → geolocator tự tắt thông báo chạy nền
    _gpsSub = null;
    _ticker?.cancel();
    _ticker = null;
    _stopwatch.stop();
  }

  void _reset() {
    status = RunStatus.idle;
    elapsed = Duration.zero;
    distance = 0;
    points.clear();
    splits.clear();
    _segment = 0;
    _startNewSegment = false;
    _lastSplitAt = Duration.zero;
    error = null;
    startTime = null;
  }
}
