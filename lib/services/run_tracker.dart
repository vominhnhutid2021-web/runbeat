import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import '../models/saved_route.dart';
import '../utils/geo.dart';
import '../utils/gps_filter.dart';
import 'cadence_detector.dart';
import 'interval_workout.dart';
import 'health_log.dart';
import 'heart_rate.dart';
import 'ghost_runner.dart';
import 'route_guide.dart';
import 'run_coach.dart';
import 'run_history.dart';
import 'step_service.dart';

enum RunStatus { idle, running, paused }

/// Chất lượng tín hiệu GPS để hiển thị cho người dùng.
enum GpsQuality { searching, good, fair, weak, demo }

/// Bộ ghi buổi chạy.
///
/// - Chế độ thật: nhận vị trí từ GPS qua geolocator. Khi chạy, geolocator
///   bật "foreground service" kèm thông báo, nên app vẫn ghi khi tắt màn hình.
/// - Chế độ demo: tự sinh vị trí chạy dọc một tuyến (cung đường đang chọn,
///   hoặc vòng hồ Tao Đàn), dùng để thử trên máy ảo hoặc khi thuyết trình.
/// - Nếu chạy theo cung đường: [guide] tính tiến độ, chỗ rẽ, lệch đường;
///   RunCoach đọc chỉ dẫn bằng giọng nói.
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

  /// Nhịp tim hiện tại (giả lập — chưa có dây đeo ngực).
  int? heartRate;

  /// Số bước mỗi phút hiện tại (null nếu không đo được).
  int? cadence;

  int get heartZone => heartRate == null ? 0 : HeartZones.zoneOf(heartRate!);

  /// Cung đường đang chạy theo (null = chạy tự do).
  SavedRoute? route;
  RouteGuide? guide;

  /// Lần chạy cũ để đua cùng (chỉ khi chạy theo cung đường).
  GhostRunner? ghost;

  /// Dẫn trước bóng ma bao nhiêu mét (âm = đang bị bỏ lại).
  double? get ghostGap => ghost?.gapMeters(distance, elapsed);

  /// Nhanh hơn bóng ma bao nhiêu giây tại cùng quãng đường.
  double? get ghostGapSec => ghost?.gapSeconds(distance, elapsed);

  /// Vị trí bóng ma trên bản đồ.
  LatLng? get ghostPosition => ghost?.positionAt(elapsed);
  GuideState? guideState;

  // ---- Nội bộ ----
  final Stopwatch _stopwatch = Stopwatch();
  StreamSubscription<Position>? _gpsSub;
  Timer? _ticker;
  int _segment = 0;
  bool _startNewSegment = false;
  Duration _lastSplitAt = Duration.zero;
  RunCoach? _coach;

  HeartRateSimulator? _hrSim;
  final List<int> _hrSamples = [];
  double _hrAccum = 0;
  int? _stepsAtStart; // số bước cảm biến lúc bắt đầu (chạy thật)
  double _cadSum = 0; // cộng dồn cadence × giây (chạy demo)
  double _cadTime = 0;
  final _bodyRand = math.Random();

  /// Bỏ qua điểm GPS sai số lớn hơn mức này (mét).
  static const _maxAccuracy = 20.0;

  /// Bỏ qua "bước nhảy" GPS nhanh hơn 7 m/s (~25 km/h, pace 2:23/km) —
  /// nhanh hơn cả kỷ lục thế giới chạy 1 km nên chắc chắn là GPS nhảy.
  static const _maxSpeed = 7.0;

  /// Làm mượt vị trí GPS.
  final _kalman = GpsKalman();

  /// Đếm bước bằng cảm biến gia tốc (chỉ khi chạy thật).
  CadenceDetector? _cadDet;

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

  Future<void> start({
    required bool simulate,
    int simSpeed = 1,
    SavedRoute? route,
    GhostRunner? ghost,
  }) async {
    _reset();
    this.ghost = route == null || ghost == null || !ghost.usable ? null : ghost;
    this.simulate = simulate;
    this.simSpeed = simSpeed;
    this.route = route;
    guide = route == null ? null : RouteGuide(route);
    _coach = RunCoach(guide: guide, routeName: route?.name, ghost: this.ghost);
    _hrSim = HeartRateSimulator(restHr: HealthLog.instance.latestRestingHr);
    _stepsAtStart = simulate ? null : StepService.instance.rawSteps;
    startTime = DateTime.now();
    status = RunStatus.running;

    if (simulate) {
      _startSimulation();
    } else {
      _kalman.reset();
      _cadDet = CadenceDetector()..start();
      _startGps();
      _stopwatch
        ..reset()
        ..start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        elapsed = _stopwatch.elapsed;
        _tickBody(1);
        notifyListeners();
      });
    }
    _coach?.onStart();
    notifyListeners();
  }

  void pause() {
    if (status != RunStatus.running) return;
    status = RunStatus.paused;
    _stopwatch.stop();
    _startNewSegment = true;
    _kalman.reset();
    _cadDet?.clearWindow();
    _coach?.onPause();
    notifyListeners();
  }

  void resume() {
    if (status != RunStatus.paused) return;
    status = RunStatus.running;
    if (!simulate) _stopwatch.start();
    _coach?.onResume();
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
        heartRates: List.of(_hrSamples),
        hrSimulated: true,
        avgCadence: _avgCadence(),
        routeId: route?.id,
      );
      // Đua với chính mình: so thời gian hoàn thành cung đường
      final g = ghost;
      final r = route;
      if (g != null && r != null) {
        final target = r.distance * 0.98;
        final mine = GhostRunner(session, label: '').timeAt(target);
        final theirs = g.timeAt(target);
        if (mine != null && theirs != null) {
          session.ghostDeltaSec = (theirs - mine).round();
          session.ghostLabel = g.label;
        }
      }
      // Buổi chạy biến tốc: gắn kết quả từng đoạn
      IntervalController.instance.finishInto(session);
      RunHistory.instance.add(session);
      _coach?.onFinish(distance, elapsed, ghostDelta: session.ghostDeltaSec);
    }
    status = RunStatus.idle;
    _coach = null;
    if (IntervalController.instance.active) IntervalController.instance.clear();
    notifyListeners();
    return session;
  }

  /// Hủy, không lưu.
  void discard() {
    _stopAll();
    _reset();
    if (IntervalController.instance.active) IntervalController.instance.clear();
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
        // icon người chạy màu trắng (drawable/ic_stat_runbeat.png)
        notificationIcon:
            AndroidResource(name: 'ic_stat_runbeat', defType: 'drawable'),
      ),
    );

    _gpsSub = Geolocator.getPositionStream(locationSettings: settings).listen(
      (p) {
        error = null;
        accuracy = p.accuracy;
        if (p.accuracy > _maxAccuracy) {
          // điểm quá kém: chỉ cập nhật chất lượng GPS, không dùng vị trí
          notifyListeners();
          return;
        }
        // làm mượt bằng bộ lọc Kalman trước khi ghi
        current = _kalman.process(p.latitude, p.longitude, p.accuracy,
            p.timestamp.millisecondsSinceEpoch);
        if (status == RunStatus.running) {
          elapsed = _stopwatch.elapsed;
          _addPoint(current!, altitude: p.altitude);
          _updateGuide();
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

  List<LatLng> _simPath = demoRoute;
  List<double> _simCum = const [];
  bool _simLoop = true;
  double _simDist = 0; // mét đã đi dọc tuyến
  int _simTick = 0;
  double _simBias = 0;

  /// Chế độ demo: cộng thêm vào tốc độ giả lập (m/s) — bài biến tốc dùng
  /// để đoạn nhanh chạy nhanh hơn, đoạn hồi sức đi chậm lại.
  double simBoost = 0;
  final _rand = math.Random();

  void _startSimulation() {
    _simPath = route?.points ?? demoRoute;
    _simCum = Geo.cumulative(_simPath);
    _simLoop = route == null || route!.isLoop;
    _simDist = 0;
    _simTick = 0;
    // mỗi buổi demo nhanh/chậm khác nhau một chút → đua bóng ma có kịch tính
    _simBias = (_rand.nextDouble() - 0.5) * 0.5;
    current = _simPath.first;
    accuracy = 5;
    _addPoint(current!, altitude: _simAltitude());
    _updateGuide();

    final interval = Duration(milliseconds: (1000 / simSpeed).round());
    _ticker = Timer.periodic(interval, (_) => _simStep());
  }

  /// Độ cao giả lập: lên xuống nhẹ vài mét để có dữ liệu độ dốc.
  double _simAltitude() => 6 + 4 * math.sin(_simDist / 180);

  void _simStep() {
    if (status != RunStatus.running) {
      _tickBody(1); // nhịp tim vẫn giảm dần khi tạm dừng
      notifyListeners();
      return;
    }
    _simTick++;
    elapsed += const Duration(seconds: 1);
    _tickBody(1);

    final total = _simCum.isEmpty ? 0.0 : _simCum.last;
    final atEnd = !_simLoop && _simDist >= total;
    if (!atEnd && total > 0) {
      // Tốc độ dao động 2,4–3,6 m/s (pace ~4:40 → 7:00) để heatmap có màu.
      final speed = 3.0 +
          0.6 * math.sin(_simTick / 45) +
          (_rand.nextDouble() - 0.5) * 0.3 +
          _simBias +
          simBoost;
      _simDist += speed;
      if (!_simLoop) _simDist = math.min(_simDist, total);

      final along = _simLoop ? _simDist % total : _simDist;
      final p = Geo.pointAt(_simPath, _simCum, along);
      // Thêm nhiễu nhỏ ~1 m cho giống GPS thật
      double jitter() => (_rand.nextDouble() - 0.5) * 0.00001;
      current = LatLng(p.latitude + jitter(), p.longitude + jitter());
      _addPoint(current!, altitude: _simAltitude());
      _updateGuide();
    }
    notifyListeners();
  }

  // =================== Nhịp tim, cadence ===================

  /// Cập nhật nhịp tim giả lập và cadence sau mỗi [seconds] giây.
  void _tickBody(double seconds) {
    final running = status == RunStatus.running;
    final pace = currentPace;
    final speed = (running && pace != null && pace > 0) ? 1000 / pace : 0.0;

    heartRate = _hrSim?.step(seconds: seconds, speed: speed, paused: !running);
    if (running && heartRate != null) {
      _hrAccum += seconds;
      if (_hrAccum >= RunSession.hrInterval) {
        _hrSamples.add(heartRate!);
        _hrAccum -= RunSession.hrInterval;
      }
    }

    if (simulate) {
      // demo: cadence tăng theo tốc độ (~160 bước/phút ở 3 m/s)
      if (running && speed > 0.5) {
        cadence = (160 + (speed - 3) * 12 + (_bodyRand.nextDouble() - 0.5) * 4)
            .round();
      } else {
        cadence = null;
      }
    } else {
      cadence = running ? _realCadence(speed) : null;
    }
    if (running && cadence != null) {
      _cadSum += cadence! * seconds;
      _cadTime += seconds;
    }
  }

  /// Cadence khi chạy thật, ưu tiên theo thứ tự:
  ///   1. cảm biến gia tốc (đếm trực tiếp, 20 giây gần nhất)
  ///   2. bộ đếm bước của máy (trung bình từ lúc bắt đầu)
  ///   3. ước lượng từ tốc độ + chiều cao — khi cảm biến đếm thiếu rõ ràng
  int? _realCadence(double speed) {
    if (speed < 0.5) return null; // đang đứng yên
    bool plausible(int? c) => c != null && c >= 60 && c <= 230;

    int? c = _cadDet?.cadence;
    if (!plausible(c)) {
      final now = StepService.instance.rawSteps;
      _stepsAtStart ??= now;
      final minutes = elapsed.inSeconds / 60;
      if (now != null && _stepsAtStart != null && minutes > 0.5) {
        c = ((now - _stepsAtStart!) / minutes).round();
      }
    }
    final est = _estimateCadence(speed);
    if (!plausible(c) || (est != null && c! < est * 0.6)) c = est;
    return c;
  }

  /// Ước lượng cadence từ tốc độ: đi bộ dựa theo sải chân (theo chiều cao),
  /// chạy bộ thường 150–190 bước/phút.
  int? _estimateCadence(double speed) {
    if (speed < 0.7) return null;
    if (speed < 2.2) {
      final stride = AppState.instance.strideMeters;
      return (speed * 60 / stride).clamp(70, 140).round();
    }
    return (150 + (speed - 2.5) * 12).clamp(145, 200).round();
  }

  /// Cadence trung bình theo thời gian (chỉ tính lúc đang di chuyển).
  int? _avgCadence() => _cadTime > 0 ? (_cadSum / _cadTime).round() : null;

  // =================== Xử lý điểm ===================

  void _updateGuide() {
    final pos = current;
    if (pos == null) return;
    if (guide != null) guideState = guide!.update(pos);
    _coach?.onUpdate(
      distance: distance,
      avgPace: avgPace,
      state: guideState,
      elapsed: elapsed,
    );
  }

  void _addPoint(LatLng pos, {double? altitude}) {
    if (points.isEmpty || _startNewSegment) {
      if (_startNewSegment) _segment++;
      _startNewSegment = false;
      points.add(TrackPoint(
        position: pos,
        elapsed: elapsed,
        distance: distance,
        segment: _segment,
        speed: 0,
        altitude: altitude,
      ));
      return;
    }

    final last = points.last;
    final d = Geo.distance(last.position, pos);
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
      altitude: altitude,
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
    _cadDet?.stop();
    _cadDet = null;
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
    route = null;
    guide = null;
    guideState = null;
    ghost = null;
    _coach = null;
    heartRate = null;
    cadence = null;
    _hrSim = null;
    _hrSamples.clear();
    _hrAccum = 0;
    _stepsAtStart = null;
    _cadSum = 0;
    _cadTime = 0;
  }
}
