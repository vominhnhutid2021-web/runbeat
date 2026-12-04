import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../app_state.dart';
import 'achievements.dart';
import 'run_history.dart';

/// Một dòng trên bảng xếp hạng tuần.
class LeaderEntry {
  const LeaderEntry({
    required this.uid,
    required this.name,
    required this.weekKm,
    required this.weekRuns,
    required this.streak,
    this.isMe = false,
    this.sample = false,
    this.avatar,
    this.avatarPreset,
  });
  final String uid;
  final String name;
  final String? avatar;
  final int? avatarPreset;
  final double weekKm;
  final int weekRuns;
  final int streak;
  final bool isMe;
  final bool sample;
}

/// Bạn bè và bảng xếp hạng tuần.
///
/// Firestore:
///   publicProfiles/{uid} → tên, mã kết bạn, km tuần này... (ai đăng nhập cũng đọc được)
///   users/{uid}.friends  → danh sách uid bạn bè (chỉ mình đọc được)
class FriendsService extends ChangeNotifier {
  FriendsService._();
  static final FriendsService instance = FriendsService._();

  final _db = FirebaseFirestore.instance;

  String? myCode;
  final List<String> _friendUids = [];
  List<LeaderEntry> leaderboard = [];
  bool loading = false;
  String? error;

  /// Hiện thêm vài bạn mẫu để demo khi chưa có bạn thật.
  bool showSamples = false;

  Timer? _publishDebounce;
  bool _listening = false;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;
  bool get signedIn => _uid != null;
  int get friendCount => _friendUids.length;

  /// Bạn bè thật (không gồm mình và bạn mẫu) — dùng để mời vào thử thách nhóm.
  List<LeaderEntry> get friends =>
      leaderboard.where((e) => !e.isMe && !e.sample).toList();

  /// Thứ Hai đầu tuần — dùng làm mã tuần.
  static DateTime weekStart([DateTime? now]) {
    final n = now ?? DateTime.now();
    return DateTime(n.year, n.month, n.day - (n.weekday - 1));
  }

  static String weekId([DateTime? now]) {
    final m = weekStart(now);
    return '${m.year}-${m.month.toString().padLeft(2, '0')}-${m.day.toString().padLeft(2, '0')}';
  }

  /// Gọi lúc mở app: tự cập nhật hồ sơ công khai khi có buổi chạy mới.
  void startListening() {
    if (_listening) return;
    _listening = true;
    RunHistory.instance.addListener(_schedulePublish);
  }

  void _schedulePublish() {
    if (!signedIn) return;
    _publishDebounce?.cancel();
    _publishDebounce = Timer(const Duration(seconds: 3), publishMyStats);
  }

  ({double km, int runs}) _myWeek() {
    final start = weekStart();
    final runs = RunHistory.instance.allOldestFirst
        .where((r) => !r.startTime.isBefore(start));
    return (
      km: runs.fold<double>(0, (s, r) => s + r.distance) / 1000,
      runs: runs.length,
    );
  }

  /// Đẩy số liệu tuần này của mình lên hồ sơ công khai.
  Future<void> publishMyStats() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final ref = _db.collection('publicProfiles').doc(uid);
      final snap = await ref.get();
      myCode = snap.data()?['code'] as String? ?? _newCode();
      final week = _myWeek();
      await ref.set({
        'name': AppState.instance.name ?? 'Người chạy',
        'avatar': AppState.instance.avatarBase64,
        'avatarPreset': AppState.instance.avatarPreset,
        'code': myCode,
        'weekId': weekId(),
        'weekKm': double.parse(week.km.toStringAsFixed(2)),
        'weekRuns': week.runs,
        'streak': ChallengeService.instance.currentStreak,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      notifyListeners();
    } catch (e) {
      debugPrint('Không cập nhật được hồ sơ công khai: $e');
    }
  }

  /// Mã kết bạn 6 ký tự, bỏ các ký tự dễ nhầm (0/O, 1/I).
  static String _newCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = math.Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  /// Sau khi đăng nhập: tải danh sách bạn và bảng xếp hạng.
  Future<void> onSignedIn() async {
    final uid = _uid;
    if (uid == null) return;
    try {
      final snap = await _db.collection('users').doc(uid).get();
      _friendUids
        ..clear()
        ..addAll(((snap.data()?['friends'] as List?) ?? const []).cast<String>());
    } catch (e) {
      debugPrint('Không tải được danh sách bạn: $e');
    }
    await publishMyStats();
    await refresh();
  }

  void onSignedOut() {
    _publishDebounce?.cancel();
    _friendUids.clear();
    leaderboard = [];
    myCode = null;
    notifyListeners();
  }

  /// Thêm bạn bằng mã. Trả về thông báo để hiện cho người dùng.
  Future<String> addFriend(String rawCode) async {
    final uid = _uid;
    if (uid == null) return 'Hãy đăng nhập để kết bạn.';
    final code = rawCode.trim().toUpperCase();
    if (code.length != 6) return 'Mã kết bạn gồm 6 ký tự.';
    if (code == myCode) return 'Đây là mã của chính bạn 🙂';
    try {
      final q = await _db
          .collection('publicProfiles')
          .where('code', isEqualTo: code)
          .limit(1)
          .get();
      if (q.docs.isEmpty) return 'Không tìm thấy người dùng có mã $code.';
      final friend = q.docs.first;
      if (_friendUids.contains(friend.id)) {
        return '${friend.data()['name']} đã là bạn của bạn.';
      }
      await _db.collection('users').doc(uid).set({
        'friends': FieldValue.arrayUnion([friend.id]),
      }, SetOptions(merge: true));
      _friendUids.add(friend.id);
      await refresh();
      return 'Đã kết bạn với ${friend.data()['name']}!';
    } catch (e) {
      return 'Không kết bạn được: $e';
    }
  }

  Future<void> removeFriend(String friendUid) async {
    final uid = _uid;
    if (uid == null) return;
    _friendUids.remove(friendUid);
    leaderboard = leaderboard.where((e) => e.uid != friendUid).toList();
    notifyListeners();
    try {
      await _db.collection('users').doc(uid).set({
        'friends': FieldValue.arrayRemove([friendUid]),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Không xóa được bạn: $e');
    }
  }

  void setShowSamples(bool v) {
    showSamples = v;
    _rebuild(leaderboard.where((e) => !e.sample).toList());
  }

  /// Tải lại bảng xếp hạng tuần (mình + bạn bè).
  Future<void> refresh() async {
    final uid = _uid;
    final entries = <LeaderEntry>[];
    final week = _myWeek();
    entries.add(LeaderEntry(
      uid: uid ?? 'me',
      name: AppState.instance.name ?? 'Bạn',
      avatar: AppState.instance.avatarBase64,
      avatarPreset: AppState.instance.avatarPreset,
      weekKm: week.km,
      weekRuns: week.runs,
      streak: ChallengeService.instance.currentStreak,
      isMe: true,
    ));

    if (uid != null && _friendUids.isNotEmpty) {
      loading = true;
      error = null;
      notifyListeners();
      try {
        final thisWeek = weekId();
        // whereIn tối đa 30 phần tử mỗi lần
        for (var i = 0; i < _friendUids.length; i += 30) {
          final ids = _friendUids.sublist(i, math.min(i + 30, _friendUids.length));
          final q = await _db
              .collection('publicProfiles')
              .where(FieldPath.documentId, whereIn: ids)
              .get();
          for (final d in q.docs) {
            final data = d.data();
            final sameWeek = data['weekId'] == thisWeek;
            entries.add(LeaderEntry(
              uid: d.id,
              name: data['name'] as String? ?? 'Bạn chạy',
              avatar: data['avatar'] as String?,
              avatarPreset: (data['avatarPreset'] as num?)?.toInt(),
              // số liệu của tuần trước thì tính 0 cho tuần này
              weekKm: sameWeek ? (data['weekKm'] as num? ?? 0).toDouble() : 0,
              weekRuns: sameWeek ? (data['weekRuns'] as num? ?? 0).toInt() : 0,
              streak: (data['streak'] as num? ?? 0).toInt(),
            ));
          }
        }
      } catch (e) {
        error = 'Không tải được bảng xếp hạng. Kiểm tra mạng và Firestore Rules.';
        debugPrint('Lỗi bảng xếp hạng: $e');
      }
      loading = false;
    }
    _rebuild(entries);
  }

  void _rebuild(List<LeaderEntry> real) {
    final all = [...real];
    if (showSamples) {
      // Bạn mẫu: số liệu cố định theo tuần để không đổi mỗi lần mở
      final seed = weekStart().day;
      final r = math.Random(seed);
      const names = ['Minh Anh', 'Quốc Bảo', 'Thu Hà', 'Gia Huy', 'Lan Chi'];
      for (var i = 0; i < names.length; i++) {
        all.add(LeaderEntry(
          uid: 'sample_$i',
          name: names[i],
          weekKm: double.parse((3 + r.nextDouble() * 25).toStringAsFixed(1)),
          weekRuns: 1 + r.nextInt(5),
          streak: r.nextInt(12),
          sample: true,
          avatarPreset: (i * 2 + 1) % 12,
        ));
      }
    }
    all.sort((a, b) => b.weekKm.compareTo(a.weekKm));
    leaderboard = all;
    notifyListeners();
  }
}
