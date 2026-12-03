import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Biểu đồ độ cao dọc cung đường (vùng tô màu).
class ElevationChart extends StatelessWidget {
  const ElevationChart({
    super.key,
    required this.elevations,
    required this.distances,
    this.height = 110,
  });

  /// Độ cao (m) tại từng điểm.
  final List<double> elevations;

  /// Quãng đường cộng dồn (m) tại từng điểm, cùng độ dài với [elevations].
  final List<double> distances;
  final double height;

  @override
  Widget build(BuildContext context) {
    final minE = elevations.reduce(math.min);
    final maxE = elevations.reduce(math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _ElevationPainter(elevations, distances),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('Thấp nhất ${minE.round()} m',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
            const Spacer(),
            Text('Cao nhất ${maxE.round()} m',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ],
    );
  }
}

class _ElevationPainter extends CustomPainter {
  _ElevationPainter(this.e, this.d);
  final List<double> e;
  final List<double> d;

  @override
  void paint(Canvas canvas, Size size) {
    if (e.length < 2 || d.last == 0) return;
    final minE = e.reduce(math.min);
    // thêm khoảng đệm để đường phẳng không dính sát đáy
    final range = math.max(10.0, e.reduce(math.max) - minE);

    Offset at(int i) => Offset(
          size.width * d[i] / d.last,
          size.height - size.height * 0.85 * (e[i] - minE) / range - 4,
        );

    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < e.length; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.lime.withValues(alpha: 0.45),
            AppColors.lime.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.lime
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ElevationPainter old) =>
      old.e != e || old.d != d;
}
