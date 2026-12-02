import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../models/run_models.dart';
import 'run_history.dart';

/// Đồng bộ hồ sơ và lịch sử chạy lên Cloud Firestore.
///
/// Cấu trúc dữ liệu:
///   users/{uid}                 → hồ sơ (chiều cao, cân nặng, mục tiêu...)
///   users/{uid}/runs/{runId}    → từng buổi chạy
///
/// Firestore tự xếp hàng các lần ghi khi mất mạng và gửi lại khi có mạng.
class CloudSync {
  CloudSync._();
  static final CloudSync instance = CloudSync._();

  final _db = FirebaseFirestore.instance;

  /// Các buổi chạy đã có trên mây (để không tải lên lại).
  final Set<String> _syncedRunIds = {};
  Timer? _profileDebounce;
  bool _applyingRemote = false;
  bool _listening = false;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _runsCol(String uid) =>
      _userDoc(uid).collection('runs');

  /// Gọi một lần lúc mở app: tự đẩy thay đổi lên mây khi đang đăng nhập.
  void startListening() {
    if (_listening) return;
    _listening = true;
    AppState.instance.addListener(_onProfileChanged);
    RunHistory.instance.addListener(_uploadNewRuns);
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
          email: user?.email ?? local.email ?? '',
          name: user?.displayName ?? local.name,
        );
      } else {
        await _uploadProfile(uid);
      }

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
    _syncedRunIds.clear();
    RunHistory.instance.load([]);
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

  // ======================= Chuyển đổi dữ liệu =======================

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
