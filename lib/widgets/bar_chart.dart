import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Biểu đồ cột đơn giản, bo tròn đầu cột.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.values,
    required this.labelFor,
    this.height = 150,
    this.dimFrom,
    this.highlight,
    this.color,
    this.goalLine,
  });

  final List<int> values;

  /// Trả về nhãn dưới cột thứ i (null = không ghi nhãn).
  final String? Function(int i) labelFor;
  final double height;

  /// Cột từ vị trí này trở đi tô mờ (ví dụ các giờ chưa tới).
  final int? dimFrom;

  /// Cột được tô nổi bật (ví dụ hôm nay).
  final int? highlight;
  /// null = màu nhấn của theme hiện tại.
  final Color? color;

  /// Vạch mục tiêu (ví dụ 10.000 bước/ngày).
  final int? goalLine;

  @override
  Widget build(BuildContext context) {
    final maxV = math.max(
      values.fold<int>(1, math.max),
      goalLine ?? 0,
    ).toDouble();
    final n = values.length;
    final gap = n > 12 ? 3.0 : 8.0;

    return Column(
      children: [
        SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                if (goalLine != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: c.maxHeight * goalLine! / maxV,
                    child: Container(
                      height: 1,
                      color: AppColors.textSecondary.withValues(alpha: 0.5),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < n; i++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: gap / 2),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                                begin: 0.0, end: values[i] / maxV),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => Container(
                              // cột tối thiểu 6px cho dễ nhìn
                              height: math.max(6.0, c.maxHeight * v),
                              decoration: BoxDecoration(
                                color: _barColor(i),
                                borderRadius: BorderRadius.circular(
                                    n > 12 ? 4 : 8),
                              ),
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
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: Text(
                  labelFor(i) ?? '',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 12,
                    color: i == highlight
                        ? AppColors.lime
                        : AppColors.textSecondary,
                    fontWeight:
                        i == highlight ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Color _barColor(int i) {
    if (dimFrom != null && i >= dimFrom!) return AppColors.limeDark;
    if (highlight != null && i != highlight) {
      return (color ?? AppColors.lime).withValues(alpha: 0.55);
    }
    return color ?? AppColors.lime;
  }
}
