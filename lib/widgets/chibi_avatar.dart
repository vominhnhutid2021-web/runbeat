import 'package:flutter/material.dart';

/// Kiểu tóc của nhân vật chibi.
enum ChibiHair { short, bun, ponytail, spiky, bob, cap }

/// Phụ kiện.
enum ChibiAccessory { none, headband, glasses }

/// Cấu hình một nhân vật chibi (tự vẽ bằng code, không dùng ảnh).
class ChibiSpec {
  const ChibiSpec({
    required this.bg,
    required this.skin,
    required this.hairColor,
    required this.hair,
    required this.shirt,
    this.accent = const Color(0xFFC1F23A),
    this.accessory = ChibiAccessory.none,
    this.happyEyes = false,
    this.openMouth = false,
  });

  final Color bg;
  final Color skin;
  final Color hairColor;
  final ChibiHair hair;
  final Color shirt;

  /// Màu băng đô / mũ.
  final Color accent;
  final ChibiAccessory accessory;

  /// Mắt cười híp (^ ^) thay cho mắt tròn.
  final bool happyEyes;
  final bool openMouth;
}

/// 12 nhân vật chibi "người chạy bộ" có sẵn.
class ChibiPresets {
  ChibiPresets._();

  static const _light = Color(0xFFFFE0C7);
  static const _medium = Color(0xFFF5C9A0);
  static const _tan = Color(0xFFE0A878);
  static const _deep = Color(0xFFB97A50);

  static const _black = Color(0xFF2B2B2B);
  static const _brown = Color(0xFF6B4226);
  static const _blond = Color(0xFFE8C26B);

  static const items = <ChibiSpec>[
    ChibiSpec(
        bg: Color(0xFFE4F7B5), skin: _light, hairColor: _black,
        hair: ChibiHair.short, shirt: Color(0xFF65A30D),
        accessory: ChibiAccessory.headband),
    ChibiSpec(
        bg: Color(0xFFFBD5E5), skin: _medium, hairColor: _brown,
        hair: ChibiHair.bun, shirt: Color(0xFFFF6B5E), happyEyes: true),
    ChibiSpec(
        bg: Color(0xFFD5E8FB), skin: _light, hairColor: Color(0xFFF472B6),
        hair: ChibiHair.ponytail, shirt: Color(0xFF3B82F6),
        accessory: ChibiAccessory.headband, accent: Colors.white,
        openMouth: true),
    ChibiSpec(
        bg: Color(0xFFFEF3C7), skin: _tan, hairColor: _blond,
        hair: ChibiHair.spiky, shirt: Color(0xFFF97316)),
    ChibiSpec(
        bg: Color(0xFFFEE2E2), skin: _medium, hairColor: _black,
        hair: ChibiHair.cap, shirt: Color(0xFF1E3A8A),
        accent: Color(0xFFEF4444)),
    ChibiSpec(
        bg: Color(0xFFEDE9FE), skin: _light, hairColor: _black,
        hair: ChibiHair.bob, shirt: Color(0xFF8B5CF6),
        accessory: ChibiAccessory.glasses),
    ChibiSpec(
        bg: Color(0xFFDCFCE7), skin: _deep, hairColor: _brown,
        hair: ChibiHair.short, shirt: Color(0xFF16A34A),
        accessory: ChibiAccessory.headband, accent: Color(0xFFFACC15),
        happyEyes: true),
    ChibiSpec(
        bg: Color(0xFFCCFBF1), skin: _light, hairColor: Color(0xFFCBD5E1),
        hair: ChibiHair.bun, shirt: Color(0xFF0D9488), openMouth: true),
    ChibiSpec(
        bg: Color(0xFFECFCCB), skin: _tan, hairColor: _black,
        hair: ChibiHair.ponytail, shirt: Color(0xFF84CC16),
        accessory: ChibiAccessory.headband, accent: Color(0xFFFF6B5E),
        happyEyes: true),
    ChibiSpec(
        bg: Color(0xFFE0E7FF), skin: _light, hairColor: Color(0xFF60A5FA),
        hair: ChibiHair.spiky, shirt: Color(0xFF4F46E5),
        accessory: ChibiAccessory.glasses),
    ChibiSpec(
        bg: Color(0xFFFFE4E6), skin: _medium, hairColor: _brown,
        hair: ChibiHair.bob, shirt: Color(0xFFEC4899), happyEyes: true),
    ChibiSpec(
        bg: Color(0xFFE4F7B5), skin: _deep, hairColor: _blond,
        hair: ChibiHair.cap, shirt: Color(0xFF1F2937),
        accent: Color(0xFFC1F23A), openMouth: true),
  ];
}

/// Vẽ avatar chibi hình tròn.
class ChibiAvatar extends StatelessWidget {
  const ChibiAvatar({super.key, required this.spec, this.size = 64});
  final ChibiSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ChibiPainter(spec)),
      );
}

class _ChibiPainter extends CustomPainter {
  _ChibiPainter(this.c);
  final ChibiSpec c;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100; // 1 đơn vị = 1% kích thước
    Offset p(double x, double y) => Offset(x * u, y * u);
    Rect r(double l, double t, double rr, double b) =>
        Rect.fromLTRB(l * u, t * u, rr * u, b * u);
    Paint fill(Color color) => Paint()..color = color;

    // Cắt mọi thứ trong hình tròn
    final circle = Path()..addOval(Offset.zero & size);
    canvas.save();
    canvas.clipPath(circle);
    canvas.drawRect(Offset.zero & size, fill(c.bg));

    // ---- Thân áo + cổ ----
    canvas.drawRRect(
      RRect.fromRectAndRadius(r(18, 78, 82, 120), Radius.circular(22 * u)),
      fill(c.shirt),
    );
    // số áo (bib) màu trắng
    canvas.drawRRect(
      RRect.fromRectAndRadius(r(40, 86, 60, 98), Radius.circular(3 * u)),
      fill(Colors.white.withValues(alpha: 0.9)),
    );
    canvas.drawRect(r(46, 89, 54, 91), fill(c.shirt));
    canvas.drawRect(r(46, 93, 54, 95), fill(c.shirt));
    canvas.drawRect(r(44, 66, 56, 80), fill(c.skin));

    final headCenter = p(50, 46);
    final headR = 27 * u;
    final head = Path()..addOval(Rect.fromCircle(center: headCenter, radius: headR));

    // ---- Tóc phía sau (vẽ trước đầu) ----
    switch (c.hair) {
      case ChibiHair.bob:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(19, 22, 81, 68), Radius.circular(24 * u)),
          fill(c.hairColor),
        );
      case ChibiHair.ponytail:
        canvas.drawOval(r(70, 36, 92, 72), fill(c.hairColor));
      case ChibiHair.bun:
        canvas.drawCircle(p(50, 16), 11 * u, fill(c.hairColor));
      case ChibiHair.cap:
        // tóc lòi ra hai bên dưới mũ (nằm sau đầu)
        canvas.drawCircle(p(25, 40), 7 * u, fill(c.hairColor));
        canvas.drawCircle(p(75, 40), 7 * u, fill(c.hairColor));
      default:
        break;
    }

    // ---- Tai + đầu ----
    canvas.drawCircle(p(23.5, 49), 5 * u, fill(c.skin));
    canvas.drawCircle(p(76.5, 49), 5 * u, fill(c.skin));
    canvas.drawPath(head, fill(c.skin));

    // ---- Tóc phía trước / mũ ----
    final cap = Path()
      ..addOval(Rect.fromCircle(center: headCenter, radius: headR + 2 * u));
    if (c.hair == ChibiHair.cap) {
      final dome = Path.combine(
          PathOperation.intersect, cap, Path()..addRect(r(0, 0, 100, 34)));
      canvas.drawPath(dome, fill(c.accent));
      // vành mũ
      canvas.drawRRect(
        RRect.fromRectAndRadius(r(44, 29, 88, 36), Radius.circular(4 * u)),
        fill(c.accent),
      );
      canvas.drawCircle(p(50, 19.5), 2.5 * u, fill(Colors.white));
    } else {
      final top = Path.combine(
          PathOperation.intersect, cap, Path()..addRect(r(0, 0, 100, 37)));
      var hair = top;
      // mái tóc gợn sóng
      for (final x in [34.0, 46.0, 58.0, 68.0]) {
        hair = Path.combine(
          PathOperation.union,
          hair,
          Path()..addOval(Rect.fromCircle(center: p(x, 36), radius: 7 * u)),
        );
      }
      if (c.hair == ChibiHair.spiky) {
        final spikes = Path()
          ..moveTo(24 * u, 32 * u)
          ..lineTo(28 * u, 12 * u)
          ..lineTo(38 * u, 24 * u)
          ..lineTo(44 * u, 6 * u)
          ..lineTo(53 * u, 22 * u)
          ..lineTo(62 * u, 7 * u)
          ..lineTo(66 * u, 24 * u)
          ..lineTo(76 * u, 13 * u)
          ..lineTo(77 * u, 33 * u)
          ..close();
        hair = Path.combine(PathOperation.union, hair, spikes);
      }
      if (c.hair == ChibiHair.bob) {
        // hai bên tóc dài xuống má
        hair = Path.combine(PathOperation.union, hair,
            Path()..addRRect(RRect.fromRectAndRadius(r(20, 30, 30, 62), Radius.circular(5 * u))));
        hair = Path.combine(PathOperation.union, hair,
            Path()..addRRect(RRect.fromRectAndRadius(r(70, 30, 80, 62), Radius.circular(5 * u))));
      }
      canvas.drawPath(hair, fill(c.hairColor));
      // ánh bóng trên tóc
      canvas.drawArc(r(34, 24, 54, 34), 3.6, 1.2, false,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * u
            ..strokeCap = StrokeCap.round);
    }

    // ---- Băng đô thể thao ----
    if (c.accessory == ChibiAccessory.headband) {
      final band = Path.combine(
          PathOperation.intersect, cap, Path()..addRect(r(0, 33, 100, 39)));
      canvas.drawPath(band, fill(c.accent));
    }

    // ---- Má hồng ----
    final blush = fill(const Color(0xFFFF8FA3).withValues(alpha: 0.55));
    canvas.drawOval(r(29, 55, 38, 60), blush);
    canvas.drawOval(r(62, 55, 71, 60), blush);

    // ---- Mắt ----
    const eyeColor = Color(0xFF1F1F1F);
    for (final x in [40.0, 60.0]) {
      if (c.happyEyes) {
        canvas.drawArc(
          Rect.fromCenter(center: p(x, 51), width: 9 * u, height: 8 * u),
          3.3,
          2.8,
          false,
          Paint()
            ..color = eyeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4 * u
            ..strokeCap = StrokeCap.round,
        );
      } else {
        canvas.drawOval(
            Rect.fromCenter(center: p(x, 50), width: 7 * u, height: 9 * u),
            fill(eyeColor));
        canvas.drawCircle(p(x - 1.2, 48), 1.7 * u, fill(Colors.white));
      }
    }

    // ---- Kính ----
    if (c.accessory == ChibiAccessory.glasses) {
      final g = Paint()
        ..color = const Color(0xFF1F1F1F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * u;
      canvas.drawCircle(p(40, 50), 7.5 * u, g);
      canvas.drawCircle(p(60, 50), 7.5 * u, g);
      canvas.drawLine(p(47.5, 50), p(52.5, 50), g);
    }

    // ---- Miệng ----
    if (c.openMouth) {
      final mouth = Path()
        ..moveTo(45 * u, 59 * u)
        ..quadraticBezierTo(50 * u, 68 * u, 55 * u, 59 * u)
        ..close();
      canvas.drawPath(mouth, fill(const Color(0xFF8B2E3C)));
      canvas.drawCircle(p(50, 63.5), 2 * u, fill(const Color(0xFFFF8FA3)));
    } else {
      canvas.drawArc(
        Rect.fromCenter(center: p(50, 58), width: 9 * u, height: 6 * u),
        0.2,
        2.74,
        false,
        Paint()
          ..color = const Color(0xFF8B2E3C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * u
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChibiPainter old) => old.c != c;
}
