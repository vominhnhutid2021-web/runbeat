import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/friends_service.dart';
import '../../services/group_challenge_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/text_input_dialog.dart';

GroupChallengeService get _svc => GroupChallengeService.instance;

String _range(GroupChallenge g) =>
    '${Fmt.date(g.start)} – ${Fmt.date(g.end)}/${g.end.year}';

String _statusText(GroupChallenge g) {
  if (g.ended) return g.completed ? 'Đã kết thúc · hoàn thành 🎉' : 'Đã kết thúc';
  if (!g.started) return 'Bắt đầu sau ${g.daysToStart} ngày';
  return g.daysLeft == 1 ? 'Ngày cuối cùng!' : 'Còn ${g.daysLeft} ngày';
}

void _snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

void _shareCode(GroupChallenge g) => SharePlus.instance.share(ShareParams(
      text: 'Tham gia thử thách "${g.name}" (${g.goalText}, ${_range(g)}) '
          'cùng mình trên RunBeat! Vào Thử thách → Thử thách nhóm → '
          'Nhập mã: ${g.code} 🏃',
    ));

// =====================================================================
// Khối "Thử thách nhóm" trong tab Thử thách
// =====================================================================

class GroupChallengesSection extends StatelessWidget {
  const GroupChallengesSection({super.key});

  Future<void> _joinByCode(BuildContext context) async {
    final code = await showTextInputDialog(
      context,
      title: 'Nhập mã thử thách',
      message: 'Mã 6 ký tự do người tạo thử thách gửi cho bạn.',
      hint: 'Ví dụ: Q7KM2X',
      confirmText: 'Tham gia',
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
        LengthLimitingTextInputFormatter(6),
      ],
    );
    if (code == null || code.isEmpty) return;
    final msg = await _svc.joinByCode(code);
    if (context.mounted) _snack(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _svc,
      builder: (context, _) {
        final s = _svc;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Thử thách nhóm',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                if (s.signedIn)
                  TextButton.icon(
                    onPressed: () => _joinByCode(context),
                    icon: const Icon(Icons.vpn_key_rounded, size: 18),
                    label: const Text('Nhập mã'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (!s.signedIn)
              _Hint(
                icon: Icons.groups_rounded,
                text:
                    'Đăng nhập để tạo thử thách riêng với bạn bè, ví dụ '
                    '"Nhóm lớp chạy 100 km trong tháng 12".',
              )
            else ...[
              for (final g in s.invitations) _InviteCard(group: g),
              for (final g in s.groups) _GroupCard(group: g),
              if (s.loaded && s.groups.isEmpty && s.invitations.isEmpty)
                _Hint(
                  icon: Icons.groups_rounded,
                  text: 'Chưa có thử thách nhóm nào. Tạo một thử thách và mời '
                      'bạn bè bằng mã kết bạn, hoặc nhập mã nhóm bạn được gửi.',
                ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.lime,
                    side: BorderSide(color: AppColors.lime),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const CreateGroupChallengeScreen()),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Tạo thử thách nhóm',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ),
          ],
        ),
      );
}

class _InviteCard extends StatefulWidget {
  const _InviteCard({required this.group});
  final GroupChallenge group;

  @override
  State<_InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends State<_InviteCard> {
  bool _busy = false;

  Future<void> _do(Future<void> Function() f, String done) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) _snack(context, done);
    } catch (e) {
      if (mounted) _snack(context, 'Lỗi: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final owner = g.people[g.ownerUid]?.name ?? 'Bạn bè';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.zone4.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.zone4.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.mail_rounded, color: AppColors.zone4, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('$owner mời bạn tham gia',
                    style: TextStyle(
                        color: AppColors.zone4, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(g.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text('${g.goalText} · ${_range(g)} · ${g.members.length} người',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _do(() => _svc.decline(g), 'Đã từ chối lời mời'),
                  child: const Text('Từ chối'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _do(() => _svc.accept(g), 'Đã tham gia "${g.name}" 🎉'),
                  child: const Text('Tham gia'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});
  final GroupChallenge group;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final me = _svc.myUid;
    final ranking = g.ranking;
    final myRank = ranking.indexWhere((m) => m.uid == me) + 1;
    final color = g.completed ? AppColors.lime : AppColors.zone2;
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GroupChallengeDetailScreen(groupId: g.id)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: g.completed
                  ? AppColors.lime.withValues(alpha: 0.6)
                  : AppColors.border),
        ),
        child: Opacity(
          opacity: g.ended ? 0.7 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.groups_rounded, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(g.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  Text(_statusText(g),
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: g.progress,
                  minHeight: 8,
                  backgroundColor: AppColors.surfaceLight,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      g.goal == GroupGoal.eachKm
                          ? '${g.finishers}/${g.members.length} người đạt ${GroupChallenge.fmtValue(g.target, g.goal)}'
                          : '${GroupChallenge.fmtValue(g.teamTotal, g.goal)} / ${GroupChallenge.fmtValue(g.target, g.goal)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  _AvatarStack(members: ranking),
                  if (myRank > 0) ...[
                    const SizedBox(width: 8),
                    Text('Hạng $myRank',
                        style: TextStyle(
                            color: AppColors.lime,
                            fontWeight: FontWeight.w800,
                            fontSize: 12)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.members});
  final List<GroupMember> members;

  @override
  Widget build(BuildContext context) {
    final shown = members.take(4).toList();
    const size = 24.0;
    return SizedBox(
      width: size + (shown.length - 1).clamp(0, 3).toInt() * 16.0 +
          (members.length > 4 ? 26 : 0),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * 16.0,
              child: ProfileAvatar(
                base64: shown[i].avatar,
                preset: shown[i].avatarPreset,
                name: shown[i].name,
                size: size,
              ),
            ),
          if (members.length > 4)
            Positioned(
              left: shown.length * 16.0 + 6,
              top: 4,
              child: Text('+${members.length - 4}',
                  style: TextStyle(
                      fontSize: 11, color: AppColors.textSecondary)),
            ),
        ],
      ),
    );
  }
}

// =====================================================================
// Chọn bạn bè để mời
// =====================================================================

Future<List<String>?> _pickFriends(
  BuildContext context, {
  List<String> exclude = const [],
  List<String> initial = const [],
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _FriendPicker(exclude: exclude, initial: initial),
  );
}

class _FriendPicker extends StatefulWidget {
  const _FriendPicker({required this.exclude, required this.initial});
  final List<String> exclude;
  final List<String> initial;

  @override
  State<_FriendPicker> createState() => _FriendPickerState();
}

class _FriendPickerState extends State<_FriendPicker> {
  late final Set<String> _sel = {...widget.initial};

  @override
  void initState() {
    super.initState();
    if (FriendsService.instance.friends.isEmpty) {
      FriendsService.instance.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: ListenableBuilder(
          listenable: FriendsService.instance,
          builder: (context, _) {
            final f = FriendsService.instance;
            final list = f.friends
                .where((e) => !widget.exclude.contains(e.uid))
                .toList();
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mời bạn bè',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text(
                      'Danh sách bạn đã kết bạn bằng mã trong tab Bạn bè. '
                      'Người được mời sẽ thấy lời mời trong tab Thử thách.',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 12),
                  if (f.loading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        f.friendCount == 0
                            ? 'Bạn chưa có bạn bè nào. Vào Thử thách → Bạn bè, '
                                'gửi mã kết bạn cho nhau trước nhé. Hoặc tạo '
                                'thử thách rồi gửi mã nhóm.'
                            : 'Tất cả bạn bè đều đã ở trong nhóm.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final e in list)
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _sel.contains(e.uid),
                              onChanged: (v) => setState(() => v == true
                                  ? _sel.add(e.uid)
                                  : _sel.remove(e.uid)),
                              secondary: ProfileAvatar(
                                base64: e.avatar,
                                preset: e.avatarPreset,
                                name: e.name,
                                size: 36,
                              ),
                              title: Text(e.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: _sel.isEmpty ? 'Xong' : 'Mời ${_sel.length} người',
                    onPressed: () => Navigator.pop(context, _sel.toList()),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// =====================================================================
// Tạo thử thách nhóm
// =====================================================================

class CreateGroupChallengeScreen extends StatefulWidget {
  const CreateGroupChallengeScreen({super.key});

  @override
  State<CreateGroupChallengeScreen> createState() =>
      _CreateGroupChallengeScreenState();
}

enum _Period { thisMonth, next7, next30, custom }

class _CreateGroupChallengeScreenState
    extends State<CreateGroupChallengeScreen> {
  final _name = TextEditingController();
  GroupGoal _goal = GroupGoal.teamKm;
  double _target = 100;
  _Period _period = _Period.thisMonth;
  DateTimeRange? _custom;
  List<String> _invites = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    FriendsService.instance.refresh();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTimeRange get _range => switch (_period) {
        _Period.thisMonth => DateTimeRange(
            start: _today,
            end: DateTime(_today.year, _today.month + 1, 0)),
        _Period.next7 => DateTimeRange(
            start: _today, end: _today.add(const Duration(days: 6))),
        _Period.next30 => DateTimeRange(
            start: _today, end: _today.add(const Duration(days: 29))),
        _Period.custom => _custom ??
            DateTimeRange(
                start: _today, end: _today.add(const Duration(days: 13))),
      };

  List<double> get _presets => switch (_goal) {
        GroupGoal.teamKm => const [50, 100, 200, 500],
        GroupGoal.eachKm => const [10, 20, 42, 100],
        GroupGoal.teamRuns => const [20, 50, 100],
      };

  double get _step => _goal == GroupGoal.teamRuns ? 1 : 5;

  String get _suggestedName {
    final r = _range;
    final when = _period == _Period.thisMonth
        ? 'trong tháng ${r.start.month}'
        : 'đến ${Fmt.date(r.end)}';
    return switch (_goal) {
      GroupGoal.teamKm => 'Nhóm chạy ${_target.round()} km $when',
      GroupGoal.eachKm => 'Mỗi người ${_target.round()} km $when',
      GroupGoal.teamRuns => 'Nhóm ${_target.round()} buổi chạy $when',
    };
  }

  Future<void> _pickCustom() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: _today,
      lastDate: _today.add(const Duration(days: 365)),
      initialDateRange: _range,
      helpText: 'Chọn thời gian thử thách',
    );
    if (r != null) {
      setState(() {
        _custom = r;
        _period = _Period.custom;
      });
    }
  }

  Future<void> _create() async {
    setState(() => _saving = true);
    try {
      final name = _name.text.trim().isEmpty ? _suggestedName : _name.text.trim();
      final r = _range;
      final id = await _svc.create(
        name: name,
        goal: _goal,
        target: _target,
        start: r.start,
        end: DateTime(r.end.year, r.end.month, r.end.day),
        inviteUids: _invites,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => GroupChallengeDetailScreen(groupId: id)),
      );
    } catch (e) {
      if (mounted) _snack(context, 'Không tạo được: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _range;
    final friendNames = {
      for (final f in FriendsService.instance.friends) f.uid: f.name,
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tạo thử thách nhóm',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Tên thử thách',
              hintText: _suggestedName,
            ),
          ),
          const SizedBox(height: 20),
          const _Label('Mục tiêu'),
          for (final g in GroupGoal.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => setState(() {
                _goal = g;
                _target = _presets[1];
              }),
              leading: Icon(
                g == _goal
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: g == _goal ? AppColors.lime : AppColors.textSecondary,
              ),
              title: Text(g.label,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                switch (g) {
                  GroupGoal.teamKm => 'Km của mọi người cộng lại',
                  GroupGoal.eachKm => 'Ai cũng phải tự chạy đủ',
                  GroupGoal.teamRuns => 'Đếm số buổi chạy của cả nhóm',
                },
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: _target - _step >= _step
                    ? () => setState(() => _target -= _step)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Text(GroupChallenge.fmtValue(_target, _goal),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w900)),
              ),
              IconButton.filledTonal(
                onPressed: () => setState(() => _target += _step),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final p in _presets)
                ChoiceChip(
                  selected: _target == p,
                  label: Text(GroupChallenge.fmtValue(p, _goal)),
                  onSelected: (_) => setState(() => _target = p),
                ),
            ],
          ),
          const SizedBox(height: 20),
          const _Label('Thời gian'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                selected: _period == _Period.thisMonth,
                label: Text('Hết tháng ${_today.month}'),
                onSelected: (_) => setState(() => _period = _Period.thisMonth),
              ),
              ChoiceChip(
                selected: _period == _Period.next7,
                label: const Text('7 ngày'),
                onSelected: (_) => setState(() => _period = _Period.next7),
              ),
              ChoiceChip(
                selected: _period == _Period.next30,
                label: const Text('30 ngày'),
                onSelected: (_) => setState(() => _period = _Period.next30),
              ),
              ActionChip(
                avatar: const Icon(Icons.date_range_rounded, size: 18),
                label: const Text('Tự chọn'),
                onPressed: _pickCustom,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Từ ${Fmt.date(r.start)} đến ${Fmt.date(r.end)}/${r.end.year} '
            '(${r.duration.inDays + 1} ngày). Chỉ tính các buổi chạy trong khoảng này.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 20),
          const _Label('Mời bạn bè'),
          if (_invites.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final u in _invites)
                  InputChip(
                    label: Text(friendNames[u] ?? 'Bạn bè'),
                    onDeleted: () => setState(() => _invites.remove(u)),
                  ),
              ],
            ),
          TextButton.icon(
            onPressed: () async {
              final sel = await _pickFriends(context, initial: _invites);
              if (sel != null) setState(() => _invites = sel);
            },
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(_invites.isEmpty
                ? 'Chọn từ danh sách bạn bè'
                : 'Sửa danh sách mời'),
          ),
          Text(
            'Sau khi tạo sẽ có mã nhóm 6 ký tự — gửi qua Zalo để ai cũng vào được.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: _saving ? 'Đang tạo...' : 'Tạo thử thách',
            onPressed: _saving ? null : _create,
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );
}

// =====================================================================
// Chi tiết thử thách nhóm
// =====================================================================

class GroupChallengeDetailScreen extends StatelessWidget {
  const GroupChallengeDetailScreen({super.key, required this.groupId});
  final String groupId;

  Future<void> _leave(BuildContext context, GroupChallenge g) async {
    final isOwner = g.ownerUid == _svc.myUid;
    final alone = g.members.length <= 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isOwner && alone ? 'Xóa thử thách?' : 'Rời nhóm?'),
        content: Text(isOwner && alone
            ? 'Bạn là thành viên duy nhất, thử thách sẽ bị xóa.'
            : 'Thành tích của bạn sẽ bị xóa khỏi bảng xếp hạng nhóm.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isOwner && alone ? 'Xóa' : 'Rời nhóm',
                style: TextStyle(color: AppColors.coral)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.pop(context);
    try {
      await _svc.leave(g);
    } catch (e) {
      debugPrint('Không rời nhóm được: $e');
    }
  }

  Future<void> _delete(BuildContext context, GroupChallenge g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa thử thách?'),
        content: const Text('Thử thách sẽ bị xóa với tất cả thành viên.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Xóa', style: TextStyle(color: AppColors.coral)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.pop(context);
    await _svc.delete(g);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _svc,
      builder: (context, _) {
        final g = _svc.byId(groupId);
        if (g == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: _svc.loaded
                  ? Text('Thử thách không còn tồn tại.',
                      style: TextStyle(color: AppColors.textSecondary))
                  : const CircularProgressIndicator(),
            ),
          );
        }
        final me = _svc.myUid;
        final isOwner = g.ownerUid == me;
        final ranking = g.ranking;
        final color = g.completed ? AppColors.lime : AppColors.zone2;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Thử thách nhóm',
                style: TextStyle(fontWeight: FontWeight.w800)),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'leave') _leave(context, g);
                  if (v == 'delete') _delete(context, g);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'leave', child: Text('Rời nhóm')),
                  if (isOwner)
                    const PopupMenuItem(
                        value: 'delete', child: Text('Xóa thử thách')),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _svc.publishProgress,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text(g.name,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('${g.goalText} · ${_range(g)} · ${_statusText(g)}',
                    style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 16),

                // ---- Tiến độ chung ----
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [color.withValues(alpha: 0.25), AppColors.surface],
                    ),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (g.completed)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Text('🎉 Cả nhóm đã hoàn thành mục tiêu!',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            g.goal == GroupGoal.eachKm
                                ? '${g.finishers}/${g.members.length}'
                                : GroupChallenge.fmtValue(g.teamTotal, g.goal),
                            style: const TextStyle(
                                fontSize: 40, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              g.goal == GroupGoal.eachKm
                                  ? 'người đã đạt ${GroupChallenge.fmtValue(g.target, g.goal)}'
                                  : '/ ${GroupChallenge.fmtValue(g.target, g.goal)}',
                              style: TextStyle(
                                  fontSize: 16,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: g.progress,
                          minHeight: 12,
                          backgroundColor: AppColors.surfaceLight,
                          valueColor: AlwaysStoppedAnimation(color),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('${(g.progress * 100).round()}% mục tiêu',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (g.goal != GroupGoal.eachKm &&
                          g.active &&
                          !g.completed) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Mỗi ngày cả nhóm cần thêm khoảng '
                          '${GroupChallenge.fmtValue((g.target - g.teamTotal) / g.daysLeft, g.goal)}.',
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),

                // ---- Bảng xếp hạng ----
                const SizedBox(height: 22),
                Text('Bảng xếp hạng (${g.members.length} người)',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                for (var i = 0; i < ranking.length; i++)
                  _MemberRow(
                    rank: i + 1,
                    member: ranking[i],
                    group: g,
                    isMe: ranking[i].uid == me,
                    isOwner: ranking[i].uid == g.ownerUid,
                  ),
                if (g.invited.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Đang chờ ${g.invited.length} người nhận lời mời…',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 13)),
                  ),

                // ---- Mời thêm ----
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mã nhóm',
                          style: TextStyle(color: AppColors.textSecondary)),
                      Row(
                        children: [
                          Expanded(
                            child: Text(g.code,
                                style: TextStyle(
                                    fontSize: 30,
                                    letterSpacing: 6,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.lime)),
                          ),
                          IconButton(
                            tooltip: 'Sao chép',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: g.code));
                              _snack(context, 'Đã sao chép mã ${g.code}');
                            },
                            icon: const Icon(Icons.copy_rounded),
                          ),
                          IconButton(
                            tooltip: 'Gửi mã',
                            onPressed: () => _shareCode(g),
                            icon: const Icon(Icons.share_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (!g.ended)
                        SecondaryButton(
                          label: 'Mời bạn bè',
                          icon: Icons.person_add_alt_1_rounded,
                          onPressed: () async {
                            final sel = await _pickFriends(
                              context,
                              exclude: [...g.members, ...g.invited],
                            );
                            if (sel == null || sel.isEmpty) return;
                            await _svc.invite(g, sel);
                            if (context.mounted) {
                              _snack(context, 'Đã gửi lời mời cho ${sel.length} người');
                            }
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Thành tích tự cập nhật sau mỗi buổi chạy. Kéo xuống để làm mới.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.rank,
    required this.member,
    required this.group,
    required this.isMe,
    required this.isOwner,
  });
  final int rank;
  final GroupMember member;
  final GroupChallenge group;
  final bool isMe;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final g = group;
    final medal = switch (rank) {
      1 => const Color(0xFFFACC15),
      2 => const Color(0xFFCBD5E1),
      3 => const Color(0xFFFB923C),
      _ => null,
    };
    final value = g.valueOf(m);
    // Thanh nhỏ: so với mục tiêu cá nhân (eachKm) hoặc với người dẫn đầu
    final top = g.ranking.isEmpty ? 0.0 : g.valueOf(g.ranking.first);
    final bar = g.goal == GroupGoal.eachKm
        ? (g.target <= 0 ? 0.0 : (m.km / g.target).clamp(0.0, 1.0))
        : (top <= 0 ? 0.0 : value / top);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: isMe ? AppColors.lime.withValues(alpha: 0.12) : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: isMe ? Border.all(color: AppColors.lime) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: medal != null
                ? Icon(Icons.workspace_premium_rounded, color: medal)
                : Text('$rank',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary)),
          ),
          const SizedBox(width: 8),
          ProfileAvatar(
            base64: m.avatar,
            preset: m.avatarPreset,
            name: m.name,
            size: 36,
            highlight: isMe,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${m.name}${isMe ? ' (bạn)' : ''}${isOwner ? ' 👑' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: bar.toDouble(),
                    minHeight: 5,
                    backgroundColor: AppColors.surfaceLight,
                    valueColor: AlwaysStoppedAnimation(
                        g.goal == GroupGoal.eachKm && m.km >= g.target
                            ? AppColors.lime
                            : AppColors.zone2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(GroupChallenge.fmtValue(value, g.goal),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              Text(
                g.goal == GroupGoal.teamRuns
                    ? GroupChallenge.fmtValue(m.km, GroupGoal.teamKm)
                    : '${m.runs} buổi',
                style:
                    TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
