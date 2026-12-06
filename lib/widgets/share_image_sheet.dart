import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_colors.dart';
import '../utils/gallery_saver.dart';

/// Bảng chia sẻ ảnh dùng chung: hiện [card] để xem trước, bấm "Chia sẻ ảnh"
/// sẽ chụp [card] thành PNG và mở bảng chia sẻ của Android
/// (Zalo, Instagram, Messenger, Facebook...).
Future<void> showShareImageSheet(
  BuildContext context, {
  required String title,
  required Widget card,
  required String text,
  required String fileName,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ShareImageSheet(
      title: title,
      card: card,
      text: text,
      fileName: fileName,
    ),
  );
}

class _ShareImageSheet extends StatefulWidget {
  const _ShareImageSheet({
    required this.title,
    required this.card,
    required this.text,
    required this.fileName,
  });
  final String title;
  final Widget card;
  final String text;
  final String fileName;

  @override
  State<_ShareImageSheet> createState() => _ShareImageSheetState();
}

class _ShareImageSheetState extends State<_ShareImageSheet> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<Uint8List?> _render() async {
    final boundary =
        _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final bytes = await _render();
      if (bytes == null) return;
      final name = widget.fileName.replaceAll('.png', '');
      final msg = await saveImageToGallery(
          bytes, '${name}_${DateTime.now().millisecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final bytes = await _render();
      if (bytes == null) return;
      await SharePlus.instance.share(ShareParams(
        text: widget.text,
        files: [XFile.fromData(bytes, mimeType: 'image/png')],
        fileNameOverrides: [widget.fileName],
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không chia sẻ được ảnh: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            RepaintBoundary(key: _key, child: widget.card),
            const SizedBox(height: 8),
            Text('Chờ bản đồ hiện đầy đủ rồi hãy chia sẻ.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 16),
            Row(
              children: [
                SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.lime,
                      side: BorderSide(color: AppColors.lime),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: _busy ? null : _save,
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Lưu',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
              height: 54,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.textOnLime,
                  shape: const StadiumBorder(),
                ),
                onPressed: _busy ? null : _share,
                icon: _busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.textOnLime),
                      )
                    : const Icon(Icons.share_rounded),
                label: const Text('Chia sẻ ảnh',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
