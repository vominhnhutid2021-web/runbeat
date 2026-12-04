import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Vẽ đường gấp khúc xanh chanh có chấm tròn ở cuối (dùng cho màn chào,
/// ảnh tổng kết, màn đang chạy...). [points] là toạ độ chuẩn hoá 0..1.
class LineChartPainter extends CustomPainter {
  LineChartPainter({
    required this.points,
    Color? color,
    this.showGrid = true,
    this.strokeWidth = 8,
  }) : color = color ?? AppColors.lime;

  final List<Offset> points;
  final Color color;
  final bool showGrid;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final grid = Paint()
        ..color = AppColors.surfaceLight
        ..strokeWidth = 1.5;
      for (var i = 1; i <= 5; i++) {
        final y = size.height * i / 6;
        // đường lưới hơi nghiêng như thiết kế
        canvas.drawLine(Offset(0, y - 10), Offset(size.width, y + 10), grid);
      }
    }

    if (points.length < 2) return;
    Offset toPx(Offset p) => Offset(p.dx * size.width, p.dy * size.height);

    final path = Path()..moveTo(toPx(points.first).dx, toPx(points.first).dy);
    for (final p in points.skip(1)) {
      final px = toPx(p);
      path.lineTo(px.dx, px.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final end = toPx(points.last);
    canvas.drawCircle(end, strokeWidth * 1.6, Paint()..color = AppColors.background);
    canvas.drawCircle(end, strokeWidth * 1.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant LineChartPainter old) =>
      old.points != points || old.color != color;
}
