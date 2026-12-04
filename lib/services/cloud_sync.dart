import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import '../models/saved_route.dart';
import 'achievements.dart';
import 'health_log.dart';
import 'route_store.dart';
import 'run_history.dart';
import 'training_plan.dart';

/// Đồng bộ hồ sơ và lịch sử chạy lên Cloud Firestore.
///
/// Cấu trúc dữ liệu:
///   users/{uid}                 → hồ sơ (chiều cao, cân nặng, mục tiêu...)
///                                  + healthLog (nhật ký sức khỏe theo ngày)
///                                  + challenges (thử thách đang tham gia)
///   users/{uid}/runs/{runId}    → từng buổi chạy
///   users/{uid}/routes/{id}     → cung đường đã lưu
///
/// Firestore tự xếp hàng các lần ghi khi mất mạng và gửi lại khi có mạng.
class CloudSync {
  CloudSync._();
  static final CloudSync instance = CloudSync._();

  final _db = FirebaseFirestore.instance;

  /// Các buổi chạy đã có trên mây (để không tải lên lại).
  final Set<String> _syncedRunIds = {};

  /// id cung đường → thời điểm sửa đã được tải lên.
  final Map<String, DateTime> _syncedRoutes = {};
  Timer? _profileDebounce;
  Timer? _healthDebounce;
  Timer? _challengeDebounce;
  Timer? _planDebounce;
  String? _lastPlanJson;
  String? _lastChallengesJson; // tránh tải lên khi không có gì thay đổi
  bool _applyingRemote = false;
  bool _listening = false;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _runsCol(String uid) =>
      _userDoc(uid).collection('runs');

  CollectionReference<Map<String, dynamic>> _routesCol(String uid) =>
      _userDoc(uid).collection('routes');

  /// Gọi một lần lúc mở app: tự đẩy thay đổi lên mây khi đang đăng nhập.
  void startListening() {
    if (_listening) return;
    _listening = true;
    AppState.instance.addListener(_onProfileChanged);
    RunHistory.instance.addListener(_uploadNewRuns);
    RouteStore.instance.addListener(_syncRoutes);
    HealthLog.instance.addListener(_onHealthChanged);
    ChallengeService.instance.addListener(_onChallengesChanged);
    TrainingPlanService.instance.addListener(_onPlanChanged);
  }

  // ======================= Đăng nhập / đăng xuất =======================

  /// Sau khi đăng nhập/đăng ký: tải dữ liệu trên mây về, gộp với dữ liệu
  /// trên máy, rồi đẩy phần máy có mà mây chưa có lên.
  Future<void> onSignedIn() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      // 1) Hồ sơ
      final snap = await _userDoc(uid).get();
      final remote = snap.data();
      if (remote != null && remote['profile'] is Map<String, dynamic>) {
        _applyingRemote = true;
        final local = AppState.instance;
        final wasOnboarded = local.onboarded;
        local.loadJson(remote['profile'] as Map<String, dynamic>);
        if (wasOnboarded) local.onboarded = true;
        _applyingRemote = false;
        // giữ trạng thái đăng nhập hiện tại (và lưu lại xuống máy)
        final user = FirebaseAuth.instance.currentUser;
        local.signIn(
          email: user?.email ?? local.email,
          phone: user?.phoneNumber ?? local.phone,
          name: user?.displayName ?? local.name,
        );
      } else {
        await _uploadProfile(uid);
      }
      if (remote != null && remote['healthLog'] is Map<String, dynamic>) {
        _applyingRemote = true;
        HealthLog.instance
            .mergeJson(remote['healthLog'] as Map<String, dynamic>);
        _applyingRemote = false;
      }
      await _uploadHealth(uid);
      if (remote != null && remote['challenges'] is Map<String, dynamic>) {
        _applyingRemote = true;
        ChallengeService.instance.loadJson(
            remote['challenges'] as Map<String, dynamic>,
            merge: true);
        _applyingRemote = false;
      }
      await _uploadChallenges(uid);
      // Giáo án: trên mây có thì lấy trên mây, không thì đẩy bản trên máy lên
      if (remote != null &&
          remote['plan'] is Map<String, dynamic> &&
          (remote['plan'] as Map).isNotEmpty) {
        _applyingRemote = true;
        TrainingPlanService.instance
            .loadJson(remote['plan'] as Map<String, dynamic>);
        _applyingRemote = false;
      }
      await _uploadPlan(uid);

      // 2) Lịch sử chạy
      final runsSnap = await _runsCol(uid).get();
      final remoteRuns = <RunSession>[];
      for (final doc in runsSnap.docs) {
        try {
          remoteRuns.add(_runFromDoc(doc.data()));
          _syncedRunIds.add(doc.id);
        } catch (e) {
          debugPrint('Bỏ qua buổi chạy lỗi ${doc.id}: $e');
        }
      }
      final merged = {
        for (final r in RunHistory.instance.allOldestFirst) r.id: r,
        for (final r in remoteRuns) r.id: r,
      };
      RunHistory.instance.load(merged.values.toList());
      await _uploadNewRuns();

      // 3) Cung đường
      final routesSnap = await _routesCol(uid).get();
      final remoteRoutes = <SavedRoute>[];
      for (final doc in routesSnap.docs) {
        try {
          final r = _routeFromDoc(doc.data());
          remoteRoutes.add(r);
          _syncedRoutes[r.id] = r.updatedAt;
        } catch (e) {
          debugPrint('Bỏ qua cung đường lỗi ${doc.id}: $e');
        }
      }
      final mergedRoutes = <String, SavedRoute>{
        for (final r in RouteStore.instance.routes) r.id: r,
      };
      for (final r in remoteRoutes) {
        final local = mergedRoutes[r.id];
        if (local == null || r.updatedAt.isAfter(local.updatedAt)) {
          mergedRoutes[r.id] = r;
        }
      }
      RouteStore.instance.load(mergedRoutes.values.toList());
      await _syncRoutes();
    } catch (e) {
      _applyingRemote = false;
      // Không chặn đăng nhập nếu đồng bộ lỗi (ví dụ chưa tạo Firestore)
      debugPrint('Đồng bộ lỗi: $e');
    }
  }

  /// Trước khi đăng xuất: xóa dữ liệu chạy trên máy để tài khoản khác
  /// đăng nhập vào không thấy dữ liệu của người trước.
  Future<void> onSignedOut() async {
    _profileDebounce?.cancel();
    // xóa dữ liệu trên máy nhưng KHÔNG đẩy bản rỗng lên mây
    _applyingRemote = true;
    HealthLog.instance.clear();
    ChallengeService.instance.clear();
    TrainingPlanService.instance.clear();
    _applyingRemote = false;
    _planDebounce?.cancel();
    _lastPlanJson = null;
    _healthDebounce?.cancel();
    _challengeDebounce?.cancel();
    _lastChallengesJson = null;
    _syncedRunIds.clear();
    _syncedRoutes.clear();
    RunHistory.instance.load([]);
    RouteStore.instance.load([]);
    RouteStore.instance.pendingDeletes.clear();
  }

  // ======================= Tải lên =======================

  void _onProfileChanged() {
    if (_applyingRemote) return;
    final uid = _uid;
    if (uid == null) return;
    _profileDebounce?.cancel();
    _profileDebounce =
        Timer(const Duration(seconds: 2), () => _uploadProfile(uid));
  }

  void _onHealthChanged() {
    if (_applyingRemote) return;
    final uid = _uid;
    if (uid == null) return;
    _healthDebounce?.cancel();
    _healthDebounce =
        Timer(const Duration(seconds: 3), () => _uploadHealth(uid));
  }

  void _onChallengesChanged() {
    if (_applyingRemote) return;
    final uid = _uid;
    if (uid == null) return;
    _challengeDebounce?.cancel();
    _challengeDebounce =
        Timer(const Duration(seconds: 3), () => _uploadChallenges(uid));
  }

  void _onPlanChanged() {
    if (_applyingRemote) return;
    final uid = _uid;
    if (uid == null) return;
    _planDebounce?.cancel();
    _planDebounce = Timer(const Duration(seconds: 3), () => _uploadPlan(uid));
  }

  Future<void> _uploadPlan(String uid) async {
    final data = TrainingPlanService.instance.toJson();
    final json = jsonEncode(data);
    if (json == _lastPlanJson) return;
    _lastPlanJson = json;
    try {
      await _userDoc(uid).set({'plan': data}, SetOptions(mergeFields: ['plan']));
    } catch (e) {
      _lastPlanJson = null;
      debugPrint('Không tải lên được giáo án: $e');
    }
  }

  Future<void> _uploadChallenges(String uid) async {
    final json = jsonEncode(ChallengeService.instance.toJson());
    if (json == _lastChallengesJson) return;
    _lastChallengesJson = json;
    try {
      await _userDoc(uid).set(
        {'challenges': ChallengeService.instance.toJson()},
        SetOptions(mergeFields: ['challenges']),
      );
    } catch (e) {
      debugPrint('Không tải lên được thử thách: $e');
    }
  }

  Future<void> _uploadHealth(String uid) async {
    try {
      // ghi đè cả trường healthLog (merge: true chỉ áp dụng cho các trường khác)
      await _userDoc(uid).set(
        {'healthLog': HealthLog.instance.toJson()},
        SetOptions(mergeFields: ['healthLog']),
      );
    } catch (e) {
      debugPrint('Không tải lên được nhật ký sức khỏe: $e');
    }
  }

  Future<void> _uploadProfile(String uid) async {
    final profile = AppState.instance.toJson()..remove('permissions');
    await _userDoc(uid).set({
      'profile': profile,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _uploadNewRuns() async {
    final uid = _uid;
    if (uid == null) return;
    for (final run in RunHistory.instance.allOldestFirst) {
      if (_syncedRunIds.contains(run.id)) continue;
      _syncedRunIds.add(run.id);
      try {
        await _runsCol(uid).doc(run.id).set(_runToDoc(run));
      } catch (e) {
        _syncedRunIds.remove(run.id); // lần sau thử lại
        debugPrint('Không tải lên được buổi chạy ${run.id}: $e');
      }
    }
  }

  /// Tải lên cung đường mới/đã sửa, xóa trên mây cung đường đã xóa.
  Future<void> _syncRoutes() async {
    final uid = _uid;
    if (uid == null) return;
    final store = RouteStore.instance;

    for (final id in store.pendingDeletes.toList()) {
      store.pendingDeletes.remove(id);
      _syncedRoutes.remove(id);
      try {
        await _routesCol(uid).doc(id).delete();
      } catch (e) {
        debugPrint('Không xóa được cung đường $id: $e');
      }
    }

    for (final r in store.routes) {
      final synced = _syncedRoutes[r.id];
      if (synced != null && !r.updatedAt.isAfter(synced)) continue;
      _syncedRoutes[r.id] = r.updatedAt;
      try {
        await _routesCol(uid).doc(r.id).set(_routeToDoc(r));
      } catch (e) {
        _syncedRoutes.remove(r.id);
        debugPrint('Không tải lên được cung đường ${r.id}: $e');
      }
    }
  }

  // ======================= Chuyển đổi dữ liệu =======================

  /// Cung đường cũng lưu danh sách điểm thành chuỗi JSON.
  Map<String, dynamic> _routeToDoc(SavedRoute r) {
    final j = r.toJson();
    final points = j.remove('points');
    final elevations = j.remove('elevations');
    return {
      ...j,
      'pointsJson': jsonEncode(points),
      'elevationsJson': elevations == null ? null : jsonEncode(elevations),
      'distance': r.distance,
    };
  }

  SavedRoute _routeFromDoc(Map<String, dynamic> d) {
    final j = Map<String, dynamic>.from(d)
      ..['points'] = jsonDecode(d['pointsJson'] as String? ?? '[]')
      ..['elevations'] = d['elevationsJson'] == null
          ? null
          : jsonDecode(d['elevationsJson'] as String);
    j
      ..remove('pointsJson')
      ..remove('elevationsJson')
      ..remove('distance');
    return SavedRoute.fromJson(j);
  }

  /// Firestore không cho mảng lồng mảng, nên lưu các điểm GPS thành chuỗi JSON.
  Map<String, dynamic> _runToDoc(RunSession r) {
    final j = r.toJson();
    final points = j.remove('points');
    return {
      ...j,
      'pointsJson': jsonEncode(points),
      'startAt': Timestamp.fromDate(r.startTime),
    };
  }

  RunSession _runFromDoc(Map<String, dynamic> d) {
    final j = Map<String, dynamic>.from(d)
      ..remove('startAt')
      ..['points'] = jsonDecode(d['pointsJson'] as String? ?? '[]');
    j.remove('pointsJson');
    return RunSession.fromJson(j);
  }
}
