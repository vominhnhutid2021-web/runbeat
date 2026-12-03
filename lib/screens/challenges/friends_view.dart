import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/friends_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/text_input_dialog.dart';
import '../onboarding/register_screen.dart';

/// Bạn bè: mã kết bạn của mình, thêm bạn, bảng xếp hạng km tuần này.
class FriendsView extends StatefulWidget {
  const FriendsView({super.key});

  @override
  State<FriendsView> createState() => _FriendsViewState();
}

class _FriendsViewState extends State<FriendsView> {
  final _friends = FriendsService.instance;

  @override
  void initState() {
    super.initState();
    if (_friends.signedIn && _friends.myCode == null) {
      _friends.publishMyStats();
    }
    _friends.refresh();
  }

  Future<void> _addFriend() async {
    final code = await showTextInputDialog(
      context,
      title: 'Thêm bạn',
      message: 'Nhập mã kết bạn 6 ký tự của bạn bè (xem trong tab Bạn bè của họ).',
      hint: 'Ví dụ: K7M2QX',
      confirmText: 'Kết bạn',
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
        LengthLimitingTextInputFormatter(6),
      ],
    );
    if (code == null || code.isEmpty) return;
    final msg = await _friends.addFriend(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _friends,
      builder: (context, _) {
        final f = _friends;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!f.signedIn)
              _SignInHint()
            else
              _MyCodeCard(code: f.myCode, onAdd: _addFriend),
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(
                  child: Text('Xếp hạng tuần này',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Tải lại',
                  onPressed: f.loading ? null : f.refresh,
                  icon: f.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.lime),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const Text('Tính từ Thứ Hai, theo tổng km chạy.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 12),
            if (f.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(f.error!,
                    style: const TextStyle(color: AppColors.coral)),
              ),
            for (var i = 0; i < f.leaderboard.length; i++)
              _LeaderRow(rank: i + 1, entry: f.leaderboard[i]),
            if (f.friendCount == 0 && !f.showSamples)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Chưa có bạn bè. Gửi mã của bạn cho bạn bè, hoặc bật "Bạn mẫu" để xem thử.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.textOnLime,
              activeTrackColor: AppColors.lime,
              title: const Text('Hiện bạn mẫu (để demo)'),
              subtitle: const Text('5 người chạy giả, không phải người thật',
                  style: TextStyle(color: AppColors.textSecondary)),
              value: f.showSamples,
              onChanged: f.setShowSamples,
            ),
          ],
        );
      },
    );
  }
}

class _SignInHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Đăng nhập để kết bạn',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text(
              'Bạn đang dùng thử. Tạo tài khoản để có mã kết bạn và lên bảng xếp hạng.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.textOnLime,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RegisterScreen()),
              ),
              child: const Text('Tạo tài khoản',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

class _MyCodeCard extends StatelessWidget {
  const _MyCodeCard({required this.code, required this.onAdd});
  final String? code;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mã kết bạn của bạn',
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  code ?? '······',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                    color: AppColors.lime,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Sao chép',
                  onPressed: code == null
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: code!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã sao chép mã')),
                          );
                        },
                  icon: const Icon(Icons.copy_rounded),
                ),
                IconButton(
                  tooltip: 'Gửi mã',
                  onPressed: code == null
                      ? null
                      : () => SharePlus.instance.share(ShareParams(
                            text: 'Kết bạn với mình trên RunBeat để thi chạy '
                                'hằng tuần nhé! Mã của mình: $code 🏃',
                          )),
                  icon: const Icon(Icons.share_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.lime,
                  side: const BorderSide(color: AppColors.lime),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('Thêm bạn bằng mã',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      );
}

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({required this.rank, required this.entry});
  final int rank;
  final LeaderEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final medal = switch (rank) {
      1 => const Color(0xFFFACC15),
      2 => const Color(0xFFCBD5E1),
      3 => const Color(0xFFFB923C),
      _ => null,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: e.isMe ? AppColors.lime.withValues(alpha: 0.12) : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: e.isMe ? Border.all(color: AppColors.lime) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: medal != null
                ? Icon(Icons.workspace_premium_rounded, color: medal)
                : Text('$rank',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary)),
          ),
          const SizedBox(width: 10),
          ProfileAvatar(
            base64: e.avatar,
            preset: e.avatarPreset,
            name: e.name,
            size: 36,
            highlight: e.isMe,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.isMe
                      ? '${e.name} (bạn)'
                      : (e.sample ? '${e.name} · mẫu' : e.name),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${e.weekRuns} buổi · 🔥 ${e.streak} ngày',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '${e.weekKm.toStringAsFixed(1).replaceAll('.', ',')} km',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          if (!e.isMe && !e.sample)
            PopupMenuButton<String>(
              color: AppColors.surface,
              icon: const Icon(Icons.more_vert,
                  size: 18, color: AppColors.textSecondary),
              onSelected: (_) => FriendsService.instance.removeFriend(e.uid),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'remove', child: Text('Xóa bạn')),
              ],
            ),
        ],
      ),
    );
  }
}
