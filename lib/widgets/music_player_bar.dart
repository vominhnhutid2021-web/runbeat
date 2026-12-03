import 'package:flutter/material.dart';

import '../services/music_service.dart';
import '../theme/app_colors.dart';

/// Thanh điều khiển nhạc nhỏ: tên bài + lùi / phát-dừng / tới.
class MusicPlayerBar extends StatefulWidget {
  const MusicPlayerBar({super.key, this.compact = false});

  /// Dạng gọn để đặt trong bảng số liệu khi chạy.
  final bool compact;

  @override
  State<MusicPlayerBar> createState() => _MusicPlayerBarState();
}

class _MusicPlayerBarState extends State<MusicPlayerBar>
    with WidgetsBindingObserver {
  final _music = MusicService.instance;

  @override
  void initState() {
    super.initState();
    _music.watch();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _music.unwatch();
    super.dispose();
  }

  /// Quay lại app sau khi bật quyền trong Cài đặt → cập nhật ngay.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _music.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _music,
      builder: (context, _) {
        final m = _music;
        final String line1;
        final String line2;
        if (m.hasTrack) {
          line1 = m.title!;
          line2 = [m.artist, m.app].whereType<String>().join(' · ');
        } else if (m.playing) {
          line1 = 'Đang phát nhạc';
          line2 = m.hasAccess ? '' : 'Chạm để hiện tên bài';
        } else {
          line1 = 'Chưa phát nhạc';
          line2 = 'Mở Spotify / YouTube Music rồi bấm ▶';
        }

        return Container(
          padding: EdgeInsets.symmetric(
              horizontal: 12, vertical: widget.compact ? 6 : 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  m.playing ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                  color: AppColors.lime,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  // chưa có quyền → chạm để mở Cài đặt cấp quyền
                  onTap: m.hasAccess ? null : () => _askAccess(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (line2.isNotEmpty)
                        Text(line2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: m.previous,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              IconButton.filled(
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.textOnLime,
                ),
                onPressed: m.playPause,
                icon: Icon(m.playing
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: m.next,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _askAccess(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hiện tên bài hát'),
        content: const Text(
          'Để hiện tên bài và ca sĩ từ Spotify, YouTube Music..., hãy bật '
          '"Quyền truy cập thông báo" cho RunBeat. RunBeat không đọc nội dung '
          'tin nhắn hay thông báo của bạn.\n\n'
          'Không bật vẫn dùng được nút phát/dừng/chuyển bài.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Để sau',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mở cài đặt',
                style: TextStyle(color: AppColors.lime)),
          ),
        ],
      ),
    );
    if (ok == true) await _music.openAccessSettings();
  }
}
