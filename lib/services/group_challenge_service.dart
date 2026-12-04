import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../app_state.dart';
import 'run_history.dart';

/// Kiểu mục tiêu của thử thách nhóm.
enum GroupGoal {
  teamKm('Cả nhóm cộng dồn km', 'km'),
  eachKm('Mỗi người đạt km', 'km'),
  teamRuns('Cả nhóm cộng dồn số buổi', 'buổi');

  const GroupGoal(this.label, this.unit);
  final String label;
  final String unit;
}

/// Thông tin hiển thị của một thành viên.
class GroupMember {
  const GroupMember({
    required this.uid,
    required this.name,
    this.avatar,
    this.avatarPreset,
    this.km = 0,
    this.runs = 0,
  });

  final String uid;
  final String name;
  final String? avatar;
  final int? avatarPreset;
  final double km;
  final int runs;
}

/// Một thử thách nhóm (lưu ở groupChallenges/{id} trên Firestore).
class GroupChallenge {
  GroupChallenge({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.code,
    required this.goal,
    required this.target,
    required this.start,
    required this.end,
    required this.members,
    required this.invited,
    required this.people,
  });

  final String id;
  final String name;
  final String ownerUid;

  /// Mã tham gia 6 ký tự.
  final String code;
  final GroupGoal goal;

  /// km hoặc số buổi.
  final double target;

  /// Ngày bắt đầu và ngày kết thúc (tính cả hai ngày).
  final DateTime start;
  final DateTime end;
  final List<String> members;
  final List<String> invited;

  /// uid → tên, ảnh, tiến độ.
  final Map<String, GroupMember> people;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get started => !_day(DateTime.now()).isBefore(start);
  bool get ended => _day(DateTime.now()).isAfter(end);
  bool get active => started && !ended;

  int get daysLeft => end.difference(_day(DateTime.now())).inDays + 1;
  int get daysToStart => start.difference(_day(DateTime.now())).inDays;

  /// Thành viên xếp theo thành tích (cao trước).
  List<GroupMember> get ranking {
    final list = [
      for (final uid in members)
        people[uid] ?? GroupMember(uid: uid, name: 'Thành viên'),
    ];
    list.sort((a, b) => valueOf(b).compareTo(valueOf(a)));
    return list;
  }

  /// Thành tích của một người theo kiểu mục tiêu.
  double valueOf(GroupMember m) =>
      goal == GroupGoal.teamRuns ? m.runs.toDouble() : m.km;

  /// Tổng của cả nhóm (km hoặc số buổi).
  double get teamTotal =>
      ranking.fold(0.0, (s, m) => s + valueOf(m));

  /// Số người đã đạt mục tiêu cá nhân (kiểu eachKm).
  int get finishers => ranking.where((m) => m.km >= target).length;

  /// Tiến độ chung 0..1.
  double get progress {
    if (target <= 0 || members.isEmpty) return 0;
    if (goal == GroupGoal.eachKm) {
      final sum = ranking.fold(
          0.0, (s, m) => s + math.min(1.0, m.km / target));
      return sum / members.length;
    }
    return math.min(1.0, teamTotal / target);
  }

  bool get completed => progress >= 1;

  /// "Cả nhóm chạy 100 km" / "Mỗi người chạy 20 km" / "Cả nhóm 50 buổi chạy"
  String get goalText {
    final t = _num(target);
    return switch (goal) {
      GroupGoal.teamKm => 'Cả nhóm chạy $t km',
      GroupGoal.eachKm => 'Mỗi người chạy $t km',
      GroupGoal.teamRuns => 'Cả nhóm $t buổi chạy',
    };
  }

  static String _num(double v) => v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1).replaceAll('.', ',');

  static String fmtValue(double v, GroupGoal g) =>
      g == GroupGoal.teamRuns ? '${v.round()} buổi' : '${_num(double.parse(v.toStringAsFixed(1)))} km';

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  factory GroupChallenge.fromDoc(String id, Map<String, dynamic> d) {
    final peopleRaw = d['people'] as Map<String, dynamic>? ?? {};
    final progRaw = d['progress'] as Map<String, dynamic>? ?? {};
    final people = <String, GroupMember>{};
    for (final e in peopleRaw.entries) {
      final p = e.value as Map<String, dynamic>;
      final g = progRaw[e.key] as Map<String, dynamic>?;
      people[e.key] = GroupMember(
        uid: e.key,
        name: p['name'] as String? ?? 'Thành viên',
        avatar: p['avatar'] as String?,
        avatarPreset: (p['avatarPreset'] as num?)?.toInt(),
        km: (g?['km'] as num?)?.toDouble() ?? 0,
        runs: (g?['runs'] as num?)?.toInt() ?? 0,
      );
    }
    return GroupChallenge(
      id: id,
      name: d['name'] as String? ?? 'Thử thách nhóm',
      ownerUid: d['ownerUid'] as String? ?? '',
      code: d['code'] as String? ?? '',
      goal: GroupGoal.values.firstWhere((g) => g.name == d['goal'],
          orElse: () => GroupGoal.teamKm),
      target: (d['target'] as num?)?.toDouble() ?? 0,
      start: DateTime.parse(d['start'] as String),
      end: DateTime.parse(d['end'] as String),
      members: ((d['members'] as List?) ?? const []).cast<String>(),
      invited: ((d['invited'] as List?) ?? const []).cast<String>(),
      people: people,
    );
  }
}

/// Thử thách nhóm giữa bạn bè, đồng bộ thời gian thực qua Firestore.
///
///   groupChallenges/{id}
///     name, ownerUid, code, goal, target, start, end
///     members: [uid]          → người đã tham gia
///     invited: [uid]          → bạn bè được mời, chưa trả lời
///     people.{uid}            → tên, ảnh đại diện
///     progress.{uid}          → {km, runs} — mỗi người tự cập nhật phần mình
class GroupChallengeService extends ChangeNotifier {
  GroupChallengeService._();
  static final GroupChallengeService instance = GroupChallengeService._();

  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('groupChallenges');

  List<GroupChallenge> groups = [];
  List<GroupChallenge> invitations = [];
  bool loaded = false;

  StreamSubscription? _groupsSub;
  StreamSubscription? _invitesSub;
  Timer? _publishDebounce;
  String? _listeningUid;

  String? get myUid => FirebaseAuth.instance.currentUser?.uid;
  bool get signedIn => myUid != null;

  GroupChallenge? byId(String id) {
    for (final g in groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// Gọi một lần lúc mở app: tự theo dõi khi đăng nhập / đăng xuất.
  void startListening() {
    FirebaseAuth.instance.authStateChanges().listen((user) => _attach(user?.uid));
    RunHistory.instance.addListener(_schedulePublish);
    AppState.instance.addListener(_schedulePublish);
  }

  void _attach(String? uid) {
    if (uid == _listeningUid) return;
    _listeningUid = uid;
    _groupsSub?.cancel();
    _invitesSub?.cancel();
    groups = [];
    invitations = [];
    loaded = false;
    notifyListeners();
    if (uid == null) return;

    _groupsSub = _col
        .where('members', arrayContains: uid)
        .snapshots()
        .listen((snap) {
      groups = [
        for (final d in snap.docs)
          if (_safe(d) case final g?) g,
      ]..sort((a, b) => b.end.compareTo(a.end));
      loaded = true;
      notifyListeners();
      _schedulePublish();
    }, onError: (e) => debugPrint('Không tải được thử thách nhóm: $e'));

    _invitesSub = _col
        .where('invited', arrayContains: uid)
        .snapshots()
        .listen((snap) {
      invitations = [
        for (final d in snap.docs)
          if (_safe(d) case final g? when !g.ended) g,
      ];
      notifyListeners();
    }, onError: (e) => debugPrint('Không tải được lời mời: $e'));
  }

  GroupChallenge? _safe(DocumentSnapshot<Map<String, dynamic>> d) {
    try {
      final data = d.data();
      return data == null ? null : GroupChallenge.fromDoc(d.id, data);
    } catch (e) {
      debugPrint('Bỏ qua thử thách lỗi ${d.id}: $e');
      return null;
    }
  }

  // ----------------------- Dữ liệu của mình -----------------------

  Map<String, dynamic> _myPerson() {
    final s = AppState.instance;
    return {
      'name': (s.name?.isNotEmpty ?? false) ? s.name : 'Người chạy',
      'avatar': s.avatarBase64,
      'avatarPreset': s.avatarPreset,
    };
  }

  /// km và số buổi của mình trong khoảng thời gian của thử thách.
  Map<String, dynamic> _myProgress(GroupChallenge g) {
    final endExclusive = g.end.add(const Duration(days: 1));
    var meters = 0.0;
    var runs = 0;
    for (final r in RunHistory.instance.allOldestFirst) {
      if (r.startTime.isBefore(g.start) || !r.startTime.isBefore(endExclusive)) {
        continue;
      }
      meters += r.distance;
      runs++;
    }
    return {
      'km': double.parse((meters / 1000).toStringAsFixed(2)),
      'runs': runs,
    };
  }

  void _schedulePublish() {
    if (!signedIn || groups.isEmpty) return;
    _publishDebounce?.cancel();
    _publishDebounce = Timer(const Duration(seconds: 3), publishProgress);
  }

  /// Cập nhật tiến độ + tên/ảnh của mình lên các nhóm đang tham gia.
  Future<void> publishProgress() async {
    final uid = myUid;
    if (uid == null) return;
    final me = _myPerson();
    for (final g in groups) {
      if (g.ended && g.end.isBefore(DateTime.now().subtract(const Duration(days: 3)))) {
        continue; // nhóm đã kết thúc lâu rồi
      }
      final mine = _myProgress(g);
      final cur = g.people[uid];
      final same = cur != null &&
          (cur.km - (mine['km'] as double)).abs() < 0.01 &&
          cur.runs == mine['runs'] &&
          cur.name == me['name'] &&
          cur.avatarPreset == me['avatarPreset'] &&
          cur.avatar == me['avatar'];
      if (same) continue;
      try {
        await _col.doc(g.id).update({
          'people.$uid': me,
          'progress.$uid': {...mine, 'at': FieldValue.serverTimestamp()},
        });
      } catch (e) {
        debugPrint('Không cập nhật được tiến độ nhóm ${g.id}: $e');
      }
    }
  }

  // ----------------------- Thao tác -----------------------

  static String _newCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = math.Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  /// Tạo thử thách. Trả về id (hoặc ném lỗi để màn hình hiện thông báo).
  Future<String> create({
    required String name,
    required GroupGoal goal,
    required double target,
    required DateTime start,
    required DateTime end,
    required List<String> inviteUids,
  }) async {
    final uid = myUid;
    if (uid == null) throw 'Hãy đăng nhập để tạo thử thách nhóm.';
    final ref = _col.doc();
    final draft = GroupChallenge(
      id: ref.id,
      name: name,
      ownerUid: uid,
      code: '',
      goal: goal,
      target: target,
      start: start,
      end: end,
      members: [uid],
      invited: inviteUids,
      people: const {},
    );
    await ref.set({
      'name': name,
      'ownerUid': uid,
      'code': _newCode(),
      'goal': goal.name,
      'target': target,
      'start': GroupChallenge.dateKey(start),
      'end': GroupChallenge.dateKey(end),
      'members': [uid],
      'invited': inviteUids.where((u) => u != uid).toList(),
      'people': {uid: _myPerson()},
      'progress': {uid: _myProgress(draft)},
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> _joinDoc(DocumentReference<Map<String, dynamic>> ref,
      GroupChallenge g) async {
    final uid = myUid!;
    await ref.update({
      'members': FieldValue.arrayUnion([uid]),
      'invited': FieldValue.arrayRemove([uid]),
      'people.$uid': _myPerson(),
      'progress.$uid': _myProgress(g),
    });
  }

  /// Tham gia bằng mã nhóm. Trả về câu thông báo.
  Future<String> joinByCode(String raw) async {
    if (myUid == null) return 'Hãy đăng nhập để tham gia thử thách nhóm.';
    final code = raw.trim().toUpperCase();
    if (code.length != 6) return 'Mã thử thách gồm 6 ký tự.';
    try {
      final q = await _col.where('code', isEqualTo: code).limit(1).get();
      if (q.docs.isEmpty) return 'Không tìm thấy thử thách với mã $code.';
      final doc = q.docs.first;
      final g = GroupChallenge.fromDoc(doc.id, doc.data());
      if (g.members.contains(myUid)) return 'Bạn đã ở trong "${g.name}" rồi.';
      if (g.ended) return '"${g.name}" đã kết thúc.';
      await _joinDoc(doc.reference, g);
      return 'Đã tham gia "${g.name}" 🎉';
    } catch (e) {
      return 'Không tham gia được: $e';
    }
  }

  Future<void> accept(GroupChallenge g) => _joinDoc(_col.doc(g.id), g);

  Future<void> decline(GroupChallenge g) => _col.doc(g.id).update({
        'invited': FieldValue.arrayRemove([myUid]),
      });

  /// Mời thêm bạn bè (đã là thành viên).
  Future<void> invite(GroupChallenge g, List<String> uids) {
    final fresh = uids.where((u) => !g.members.contains(u)).toList();
    if (fresh.isEmpty) return Future.value();
    return _col.doc(g.id).update({'invited': FieldValue.arrayUnion(fresh)});
  }

  /// Rời nhóm. Người tạo rời khi chỉ còn một mình → xóa luôn thử thách.
  Future<void> leave(GroupChallenge g) async {
    final uid = myUid;
    if (uid == null) return;
    if (g.ownerUid == uid && g.members.length <= 1) {
      await _col.doc(g.id).delete();
      return;
    }
    await _col.doc(g.id).update({
      'members': FieldValue.arrayRemove([uid]),
      'people.$uid': FieldValue.delete(),
      'progress.$uid': FieldValue.delete(),
    });
  }

  /// Người tạo xóa thử thách.
  Future<void> delete(GroupChallenge g) => _col.doc(g.id).delete();
}
