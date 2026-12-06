import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:share_plus/share_plus.dart';

import '../../models/run_models.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/gallery_saver.dart';
import '../onboarding/welcome_screen.dart' show AppLogo;

/// Kiểu khối số liệu (sticker) đặt trên ảnh.
enum _Style {
  vertical('Dọc', Offset(0, 0)),
  horizontal('Ngang', Offset(0, 0.32)),
  compact('Gọn', Offset(-0.12, -0.34));

  const _Style(this.label, this.defaultOffset);
  final String label;

  /// Vị trí mặc định của tâm khối, tính theo tỉ lệ khung
  /// (0,0 = giữa ảnh; ±0.5 = mép ảnh).
  final Offset defaultOffset;
}

/// Khung ảnh.
enum _Ratio {
  story('9:16', 9 / 16),
  portrait('4:5', 4 / 5),
  square('1:1', 1);

  const _Ratio(this.label, this.value);
  final String label;
  final double value;
}

/// "38 phút 24 giây" / "1 giờ 02 phút"
String _durationText(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  if (h > 0) return '$h giờ ${m.toString().padLeft(2, '0')} phút';
  return '$m phút $s giây';
}

/// Ảnh chia sẻ kiểu Strava: ảnh chụp (hoặc nền trong suốt) + khối số liệu
/// và lộ trình. Khối số liệu kéo được tới bất kỳ đâu trên ảnh và
/// chụm/xòe 2 ngón để thu nhỏ/phóng to.
class PhotoShareScreen extends StatefulWidget {
  const PhotoShareScreen({super.key, required this.run});
  final RunSession run;

  @override
  State<PhotoShareScreen> createState() => _PhotoShareScreenState();
}

class _PhotoShareScreenState extends State<PhotoShareScreen> {
  final _key = GlobalKey();
  Uint8List? _photo;
  bool _transparent = false;
  _Style _style = _Style.vertical;
  _Ratio _ratio = _Ratio.story;
  Color _accent = const Color(0xFFC1F23A);
  bool _showHr = false;
  bool _showKcal = false;
  bool _showLogo = true;
  bool _busy = false;

  /// Vị trí tâm khối số liệu (tỉ lệ theo khung, 0,0 = giữa).
  Offset _offset = _Style.vertical.defaultOffset;

  /// Cỡ cả khối số liệu.
  double _scale = 1;

  /// Cỡ hình lộ trình bên trong khối.
  double _routeScale = 1;

  // trạng thái lúc bắt đầu cử chỉ
  double _scaleAtStart = 1;

  static const _minScale = 0.35;
  static const _maxScale = 2.5;

  static const _accents = [
    Color(0xFFC1F23A), // xanh chanh RunBeat
    Color(0xFFFF6B1A), // cam
    Color(0xFFFFFFFF), // trắng
    Color(0xFFFF4D6D), // hồng đỏ
    Color(0xFF38BDF8), // xanh dương
  ];

  Future<void> _pick(ImageSource source) async {
    try {
      final f = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2160,
        maxHeight: 2160,
        imageQuality: 90,
      );
      if (f == null) return;
      final bytes = await f.readAsBytes();
      setState(() {
        _photo = bytes;
        _transparent = false;
      });
    } catch (e) {
      _snack('Không mở được ảnh: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _setStyle(_Style s) => setState(() {
        _style = s;
        _offset = s.defaultOffset;
        _scale = 1;
      });

  void _resetPosition() => setState(() {
        _offset = _style.defaultOffset;
        _scale = 1;
        _routeScale = 1;
      });

  /// Chụp khung xem trước thành PNG rộng 1080 px.
  Future<Uint8List?> _render() async {
    final boundary =
        _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final ratio = 1080 / boundary.size.width;
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final bytes = await _render();
      if (bytes == null) return;
      final run = widget.run;
      await SharePlus.instance.share(ShareParams(
        text: 'Mình vừa chạy ${Fmt.km(run.distance)} km '
            'trong ${_durationText(run.duration)} với RunBeat! 🏃',
        files: [XFile.fromData(bytes, mimeType: 'image/png')],
        fileNameOverrides: ['runbeat_${run.id}.png'],
      ));
    } catch (e) {
      _snack('Không chia sẻ được ảnh: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Lưu ảnh vào Thư viện ảnh của máy (album "RunBeat").
  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final bytes = await _render();
      if (bytes == null) return;
      final msg = await saveImageToGallery(bytes,
          'runbeat_${widget.run.id}_${DateTime.now().millisecondsSinceEpoch}');
      _snack(msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ảnh chia sẻ',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Đặt lại vị trí',
            onPressed: _resetPosition,
            icon: const Icon(Icons.center_focus_strong_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // ---- Xem trước (kéo / chụm để chỉnh khối số liệu) ----
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Center(
                child: AspectRatio(
                  aspectRatio: _ratio.value,
                  child: LayoutBuilder(builder: (context, c) {
                    final size = c.biggest;
                    return GestureDetector(
                      onDoubleTap: _resetPosition,
                      onScaleStart: (_) => _scaleAtStart = _scale,
                      onScaleUpdate: (d) => setState(() {
                        // kéo: dời tâm theo ngón tay (đổi sang tỉ lệ khung)
                        final o = _offset +
                            Offset(d.focalPointDelta.dx / size.width,
                                d.focalPointDelta.dy / size.height);
                        _offset = Offset(o.dx.clamp(-0.5, 0.5).toDouble(),
                            o.dy.clamp(-0.5, 0.5).toDouble());
                        // chụm 2 ngón: đổi cỡ
                        if (d.pointerCount >= 2) {
                          _scale = (_scaleAtStart * d.scale)
                              .clamp(_minScale, _maxScale)
                              .toDouble();
                        }
                      }),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // nền ô cờ chỉ để xem trước chế độ trong suốt
                          if (_transparent)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: const CustomPaint(
                                  painter: _CheckerPainter()),
                            ),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: RepaintBoundary(
                              key: _key,
                              child: _ShareCanvas(
                                run: run,
                                photo: _transparent ? null : _photo,
                                transparent: _transparent,
                                style: _style,
                                accent: _accent,
                                showHr: _showHr,
                                showKcal: _showKcal,
                                showLogo: _showLogo,
                                offset: _offset,
                                scale: _scale,
                                routeScale: _routeScale,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Kéo để di chuyển · chụm 2 ngón để thu nhỏ/phóng to · chạm đúp để đặt lại',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
          ),

          // ---- Tùy chọn ----
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.photo_camera_rounded,
                          label: 'Chụp ảnh',
                          onTap: () => _pick(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.photo_library_rounded,
                          label: 'Thư viện',
                          onTap: () => _pick(ImageSource.gallery),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.layers_clear_rounded,
                          label: 'Trong suốt',
                          selected: _transparent,
                          onTap: () =>
                              setState(() => _transparent = !_transparent),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final st in _Style.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(st.label),
                              selected: _style == st,
                              onSelected: (_) => _setStyle(st),
                            ),
                          ),
                        const SizedBox(width: 6),
                        for (final r in _Ratio.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(r.label),
                              selected: _ratio == r,
                              onSelected: (_) => setState(() => _ratio = r),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final c in _accents)
                        GestureDetector(
                          onTap: () => setState(() => _accent = c),
                          child: Container(
                            width: 28,
                            height: 28,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _accent == c
                                    ? AppColors.textPrimary
                                    : AppColors.border,
                                width: _accent == c ? 3 : 1,
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (run.heartRates.isNotEmpty)
                        _MiniToggle(
                          label: '❤',
                          on: _showHr,
                          onTap: () => setState(() => _showHr = !_showHr),
                        ),
                      _MiniToggle(
                        label: 'kcal',
                        on: _showKcal,
                        onTap: () => setState(() => _showKcal = !_showKcal),
                      ),
                      _MiniToggle(
                        label: 'Logo',
                        on: _showLogo,
                        onTap: () => setState(() => _showLogo = !_showLogo),
                      ),
                    ],
                  ),
                  _SizeSlider(
                    icon: Icons.open_in_full_rounded,
                    label: 'Kích thước',
                    value: _scale,
                    min: _minScale,
                    max: _maxScale,
                    onChanged: (v) => setState(() => _scale = v),
                  ),
                  _SizeSlider(
                    icon: Icons.route_rounded,
                    label: 'Lộ trình',
                    value: _routeScale,
                    min: 0.4,
                    max: 1.8,
                    onChanged: (v) => setState(() => _routeScale = v),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.lime,
                              side: BorderSide(color: AppColors.lime),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: _busy ? null : _save,
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('Lưu ảnh',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: SizedBox(
                          height: 50,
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
                                        strokeWidth: 2,
                                        color: AppColors.textOnLime),
                                  )
                                : const Icon(Icons.ios_share_rounded),
                            label: Text(
                              _transparent ? 'Chia sẻ sticker' : 'Chia sẻ',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniToggle extends StatelessWidget {
  const _MiniToggle(
      {required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: on ? AppColors.lime : AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: on ? AppColors.textOnLime : AppColors.textPrimary,
                )),
          ),
        ),
      );
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.lime.withValues(alpha: 0.18)
                : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(14),
            border: selected ? Border.all(color: AppColors.lime) : null,
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: selected ? AppColors.lime : AppColors.textPrimary),
              const SizedBox(height: 4),
              Text(label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}

// =====================================================================
// Ảnh xuất ra: nền + khối số liệu đặt tự do
// =====================================================================

class _ShareCanvas extends StatelessWidget {
  const _ShareCanvas({
    required this.run,
    required this.photo,
    required this.transparent,
    required this.style,
    required this.accent,
    required this.showHr,
    required this.showKcal,
    required this.showLogo,
    required this.offset,
    required this.scale,
    required this.routeScale,
  });

  final RunSession run;
  final Uint8List? photo;
  final bool transparent;
  final _Style style;
  final Color accent;
  final bool showHr;
  final bool showKcal;
  final bool showLogo;

  /// Tâm khối số liệu theo tỉ lệ khung (0,0 = giữa).
  final Offset offset;
  final double scale;
  final double routeScale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Kích thước chữ tính theo bề rộng khung → xem trước và ảnh xuất giống hệt
      final w = c.maxWidth;
      final h = c.maxHeight;
      final stats = <(String, String)>[
        ('Quãng đường', '${Fmt.km(run.distance)} km'),
        ('Nhịp độ', '${Fmt.pace(run.avgPace)} /km'),
        ('Thời gian', _durationText(run.duration)),
        if (showHr && run.avgHr != null) ('Nhịp tim TB', '${run.avgHr} bpm'),
        if (showKcal) ('Năng lượng', '${run.calories} kcal'),
      ];
      final pts = run.points.map((p) => p.position).toList();

      final block = switch (style) {
        _Style.vertical => _vertical(w, stats, pts),
        _Style.horizontal => _horizontal(w, stats, pts),
        _Style.compact => _compact(w, stats, pts),
      };

      return Stack(
        fit: StackFit.expand,
        children: [
          // ---- Nền ----
          if (photo != null)
            Image.memory(photo!, fit: BoxFit.cover)
          else if (!transparent)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1B1F27), Color(0xFF0E1116)],
                ),
              ),
            ),
          // làm tối nhẹ ảnh để chữ trắng luôn đọc được
          if (photo != null)
            ColoredBox(color: Colors.black.withValues(alpha: 0.15)),

          // ---- Khối số liệu: dời tới [offset], phóng theo [scale] ----
          Center(
            child: Transform.translate(
              offset: Offset(offset.dx * w, offset.dy * h),
              child: Transform.scale(
                scale: scale,
                // không giới hạn kích thước: khối có thể lớn hơn khung khi phóng to
                child: OverflowBox(
                  maxWidth: w * 1.2,
                  maxHeight: h * 1.5,
                  child: block,
                ),
              ),
            ),
          ),
        ],
      );
    });
  }

  List<Shadow> get _shadow => const [
        Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 1)),
      ];

  Widget _logo(double w) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLogo(size: w * 0.075),
          SizedBox(width: w * 0.02),
          Text('RUNBEAT',
              style: TextStyle(
                color: Colors.white,
                fontSize: w * 0.065,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                letterSpacing: w * 0.004,
                shadows: _shadow,
              )),
        ],
      );

  Widget _route(double size, List<LatLng> pts) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RouteShapePainter(pts, accent, strokeWidth: size * 0.035),
        ),
      );

  /// Giống Strava: số liệu xếp dọc, lộ trình bên dưới, logo cuối.
  Widget _vertical(double w, List<(String, String)> stats, List<LatLng> pts) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (label, value) in stats) ...[
          Text(label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: w * 0.045,
                fontWeight: FontWeight.w600,
                shadows: _shadow,
              )),
          Text(value,
              style: TextStyle(
                color: Colors.white,
                fontSize: w * (stats.length > 3 ? 0.085 : 0.1),
                fontWeight: FontWeight.w800,
                height: 1.15,
                shadows: _shadow,
              )),
          SizedBox(height: w * 0.035),
        ],
        if (pts.length >= 2) ...[
          SizedBox(height: w * 0.01),
          _route(w * 0.38 * routeScale, pts),
        ],
        if (showLogo) ...[
          SizedBox(height: w * 0.05),
          _logo(w),
        ],
      ],
    );
  }

  /// Số liệu xếp ngang, lộ trình bên phải.
  Widget _horizontal(
      double w, List<(String, String)> stats, List<LatLng> pts) {
    return SizedBox(
      width: w * 0.9,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Wrap(
                  spacing: w * 0.06,
                  runSpacing: w * 0.03,
                  children: [
                    for (final (label, value) in stats)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label.toUpperCase(),
                              style: TextStyle(
                                color: accent,
                                fontSize: w * 0.032,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                shadows: _shadow,
                              )),
                          Text(value,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: w * 0.065,
                                fontWeight: FontWeight.w900,
                                shadows: _shadow,
                              )),
                        ],
                      ),
                  ],
                ),
              ),
              if (pts.length >= 2) _route(w * 0.26 * routeScale, pts),
            ],
          ),
          if (showLogo) ...[
            SizedBox(height: w * 0.04),
            _logo(w * 0.8),
          ],
        ],
      ),
    );
  }

  /// Số km to, các số liệu khác nhỏ bên dưới, lộ trình bên phải.
  Widget _compact(double w, List<(String, String)> stats, List<LatLng> pts) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${Fmt.km(run.distance)} km',
                    style: TextStyle(
                      color: accent,
                      fontSize: w * 0.12,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      shadows: _shadow,
                    )),
                SizedBox(height: w * 0.015),
                for (final (label, value) in stats.skip(1))
                  Text('$label  $value',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: w * 0.042,
                        fontWeight: FontWeight.w700,
                        shadows: _shadow,
                      )),
              ],
            ),
            if (pts.length >= 2) ...[
              SizedBox(width: w * 0.04),
              _route(w * 0.24 * routeScale, pts),
            ],
          ],
        ),
        if (showLogo) ...[
          SizedBox(height: w * 0.03),
          _logo(w * 0.6),
        ],
      ],
    );
  }
}

/// Vẽ hình dạng lộ trình (không có bản đồ) vừa khít trong khung vuông.
class _RouteShapePainter extends CustomPainter {
  _RouteShapePainter(this.pts, this.color, {required this.strokeWidth});
  final List<LatLng> pts;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    // Chiếu phẳng: kinh độ nhân cos(vĩ độ) để không bị méo ngang
    final lat0 = pts.first.latitude * math.pi / 180;
    final xs = [for (final p in pts) p.longitude * math.cos(lat0)];
    final ys = [for (final p in pts) -p.latitude];
    final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    final spanX = math.max(maxX - minX, 1e-9);
    final spanY = math.max(maxY - minY, 1e-9);
    final pad = strokeWidth;
    final scale = math.min(
        (size.width - pad * 2) / spanX, (size.height - pad * 2) / spanY);
    final offX = (size.width - spanX * scale) / 2;
    final offY = (size.height - spanY * scale) / 2;

    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = offX + (xs[i] - minX) * scale;
      final y = offY + (ys[i] - minY) * scale;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    // viền tối mờ để nét nổi trên mọi nền ảnh
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_RouteShapePainter old) =>
      old.pts != pts || old.color != color || old.strokeWidth != strokeWidth;
}

/// Nền ô cờ (xám/trắng) báo hiệu vùng trong suốt — chỉ hiện khi xem trước.
class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final a = Paint()..color = const Color(0xFF3A3F4A);
    final b = Paint()..color = const Color(0xFF2A2E37);
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        final even = ((x / cell).floor() + (y / cell).floor()).isEven;
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), even ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Thanh kéo chỉnh cỡ (chữ / lộ trình), bấm đúp nhãn để về mặc định.
class _SizeSlider extends StatelessWidget {
  const _SizeSlider({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            GestureDetector(
              onDoubleTap: () => onChanged(1),
              child: SizedBox(
                width: 58,
                child: Text(label,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ),
            ),
            Expanded(
              child: Slider(
                value: value,
                min: min,
                max: max,
                activeColor: AppColors.lime,
                onChanged: onChanged,
              ),
            ),
            SizedBox(
              width: 42,
              child: Text('${(value * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}
