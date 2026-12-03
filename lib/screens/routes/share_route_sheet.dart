import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/saved_route.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/geo.dart';
import '../onboarding/welcome_screen.dart' show AppLogo;
import 'route_widgets.dart';

/// Bảng chia sẻ cung đường: ảnh (Zalo, Instagram, Messenger...), link, sao chép.
Future<void> showShareRouteSheet(BuildContext context, SavedRoute route) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ShareRouteSheet(route: route),
  );
}

/// Link Google Maps chỉ đường đi bộ theo cung đường (mở được trên mọi máy).
Uri routeMapsLink(SavedRoute r) {
  String fmt(LatLng p) =>
      '${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}';
  final cum = Geo.cumulative(r.points);
  // Ứng dụng Google Maps trên điện thoại chỉ nhận ít điểm dừng → lấy 3 điểm
  final fractions = r.isLoop ? [0.25, 0.5, 0.75] : [0.33, 0.66];
  final waypoints = [
    for (final f in fractions) fmt(Geo.pointAt(r.points, cum, cum.last * f)),
  ].join('|');
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'origin': fmt(r.points.first),
    'destination': fmt(r.isLoop ? r.points.first : r.points.last),
    'waypoints': waypoints,
    'travelmode': 'walking',
  });
}

class _ShareRouteSheet extends StatefulWidget {
  const _ShareRouteSheet({required this.route});
  final SavedRoute route;

  @override
  State<_ShareRouteSheet> createState() => _ShareRouteSheetState();
}

class _ShareRouteSheetState extends State<_ShareRouteSheet> {
  final _cardKey = GlobalKey();
  bool _busy = false;

  SavedRoute get r => widget.route;

  String get _message =>
      'Cung đường "${r.name}" · ${Fmt.km(r.distance)} km '
      '(${r.type.label}) — chạy cùng mình trên RunBeat nhé! 🏃\n'
      '${routeMapsLink(r)}';

  /// Chụp thẻ xem trước thành ảnh PNG.
  Future<Uint8List?> _captureCard() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final bytes = await _captureCard();
      if (bytes == null) return;
      await SharePlus.instance.share(ShareParams(
        text: _message,
        files: [XFile.fromData(bytes, mimeType: 'image/png')],
        fileNameOverrides: ['runbeat_${r.id}.png'],
      ));
    } catch (e) {
      _toast('Không chia sẻ được ảnh: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareLink() async {
    await SharePlus.instance.share(ShareParams(text: _message));
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: routeMapsLink(r).toString()));
    _toast('Đã sao chép link Google Maps');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final gain = r.elevationGain;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chia sẻ cung đường',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),

            // ---- Thẻ xem trước (sẽ được chụp thành ảnh) ----
            RepaintBoundary(
              key: _cardKey,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  color: AppColors.background,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 200,
                        child: IgnorePointer(child: RouteMiniMap(route: r)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.name,
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      '${Fmt.km(r.distance)} km',
                                      r.type.label,
                                      if (gain != null) '+${gain.round()} m',
                                    ].join(' · '),
                                    style: const TextStyle(
                                        color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            const AppLogo(size: 36),
                            const SizedBox(width: 8),
                            const Text('RunBeat',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.lime)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Chờ bản đồ hiện đầy đủ rồi hãy chia sẻ ảnh.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 16),

            _ShareOption(
              icon: Icons.image_rounded,
              title: 'Chia sẻ ảnh',
              subtitle: 'Zalo, Instagram, Messenger, Facebook...',
              busy: _busy,
              onTap: _busy ? null : _shareImage,
            ),
            _ShareOption(
              icon: Icons.link_rounded,
              title: 'Chia sẻ link',
              subtitle: 'Gửi link Google Maps chỉ đường đi bộ',
              onTap: _shareLink,
            ),
            _ShareOption(
              icon: Icons.copy_rounded,
              title: 'Sao chép link',
              subtitle: 'Dán vào tin nhắn bất kỳ',
              onTap: _copyLink,
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareOption extends StatelessWidget {
  const _ShareOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.busy = false,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.lime.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.lime),
                )
              : Icon(icon, color: AppColors.lime),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: AppColors.textSecondary)),
      );
}
