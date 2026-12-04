import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Biểu đồ đường nhỏ (ví dụ cân nặng 30 ngày). Giá trị null = ngày không có số.
class MiniLineChart extends StatelessWidget {
  const MiniLineChart({
    super.key,
    required this.values,
    this.height = 120,
    this.color,
  });

  final List<double?> values;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _LinePainter(values, color ?? AppColors.lime)),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.color);
  final List<double?> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = <int, double>{
      for (var i = 0; i < values.length; i++)
        if (values[i] != null) i: values[i]!,
    };
    if (pts.isEmpty) return;
    var lo = pts.values.reduce(math.min);
    var hi = pts.values.reduce(math.max);
    if (hi - lo < 1) {
      lo -= 0.5;
      hi += 0.5;
    }
    final n = math.max(1, values.length - 1);
    Offset at(int i, double v) => Offset(
          size.width * i / n,
          size.height - 8 - (size.height - 16) * (v - lo) / (hi - lo),
        );

    // lưới ngang mờ
    final grid = Paint()
      ..color = AppColors.surfaceLight
      ..strokeWidth = 1;
    for (var k = 0; k <= 2; k++) {
      final y = 8 + (size.height - 16) * k / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final path = Path();
    var first = true;
    for (final e in pts.entries) {
      final o = at(e.key, e.value);
      if (first) {
        path.moveTo(o.dx, o.dy);
        first = false;
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final last = pts.entries.last;
    canvas.drawCircle(at(last.key, last.value), 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}
