import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../models/saved_route.dart';
import '../../theme/app_colors.dart';
import '../../widgets/run_map.dart';

/// Màu và biểu tượng riêng cho từng loại cung đường.
extension RouteTypeStyle on RouteType {
  IconData get icon => switch (this) {
        RouteType.park => Icons.park_rounded,
        RouteType.river => Icons.water_rounded,
        RouteType.street => Icons.location_city_rounded,
        RouteType.track => Icons.stadium_rounded,
        RouteType.other => Icons.place_rounded,
      };

  Color get color => switch (this) {
        RouteType.park => const Color(0xFF22C55E),
        RouteType.river => const Color(0xFF38BDF8),
        RouteType.street => AppColors.zone4,
        RouteType.track => AppColors.coral,
        RouteType.other => AppColors.textSecondary,
      };
}

/// Nhãn loại cung đường (Công viên, Bờ sông...).
class RouteTypeBadge extends StatelessWidget {
  const RouteTypeBadge({super.key, required this.type});
  final RouteType type;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: type.color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(type.icon, size: 14, color: type.color),
            const SizedBox(width: 5),
            Text(type.label,
                style: TextStyle(
                    fontSize: 12,
                    color: type.color,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

/// Bản đồ nhỏ hiện một cung đường (không kéo/zoom được).
class RouteMiniMap extends StatelessWidget {
  const RouteMiniMap({super.key, required this.route, this.interactive = false});
  final SavedRoute route;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    return RunMap(
      center: route.points.first,
      fitPoints: route.points,
      interactive: interactive,
      polylines: [
        Polyline(points: route.points, color: AppColors.lime, strokeWidth: 5),
      ],
      startMarker: route.points.first,
    );
  }
}

/// Bảng chọn tên + loại khi lưu cung đường. Trả về (tên, loại) hoặc null.
Future<(String, RouteType)?> showSaveRouteSheet(
  BuildContext context, {
  String initialName = '',
  RouteType initialType = RouteType.park,
  String title = 'Lưu cung đường',
}) {
  return showModalBottomSheet<(String, RouteType)>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SaveRouteSheet(
      title: title,
      initialName: initialName,
      initialType: initialType,
    ),
  );
}

class _SaveRouteSheet extends StatefulWidget {
  const _SaveRouteSheet({
    required this.title,
    required this.initialName,
    required this.initialType,
  });
  final String title;
  final String initialName;
  final RouteType initialType;

  @override
  State<_SaveRouteSheet> createState() => _SaveRouteSheetState();
}

class _SaveRouteSheetState extends State<_SaveRouteSheet> {
  // Bảng tự quản lý controller → không lỗi khi đóng (xem text_input_dialog.dart)
  late final _name = TextEditingController(text: widget.initialName);
  late RouteType _type = widget.initialType;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Hãy đặt tên cho cung đường');
      return;
    }
    Navigator.pop(context, (name, _type));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // đẩy bảng lên trên bàn phím
      padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 20),
              TextField(
                controller: _name,
                autofocus: widget.initialName.isEmpty,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Ví dụ: Vòng hồ buổi sáng',
                  errorText: _error,
                ),
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 20),
              const Text('Loại cung đường',
                  style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in RouteType.values)
                    ChoiceChip(
                      label: Text(t.label),
                      avatar: Icon(t.icon,
                          size: 16,
                          color: _type == t
                              ? AppColors.textOnLime
                              : t.color),
                      selected: _type == t,
                      showCheckmark: false,
                      selectedColor: AppColors.lime,
                      backgroundColor: AppColors.surfaceLight,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _type == t
                            ? AppColors.textOnLime
                            : AppColors.textPrimary,
                      ),
                      side: BorderSide.none,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.textOnLime,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  onPressed: _save,
                  child: const Text('Lưu'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Công tắc chế độ demo + chọn tốc độ tua (dùng ở màn chi tiết cung đường).
class DemoToggle extends StatelessWidget {
  const DemoToggle({
    super.key,
    required this.enabled,
    required this.speed,
    required this.onEnabled,
    required this.onSpeed,
  });

  final bool enabled;
  final int speed;
  final ValueChanged<bool> onEnabled;
  final ValueChanged<int> onSpeed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Chế độ demo (giả lập GPS)',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Switch(
                value: enabled,
                activeThumbColor: AppColors.textOnLime,
                activeTrackColor: AppColors.lime,
                onChanged: onEnabled,
              ),
            ],
          ),
          if (enabled)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 10),
              child: Row(
                children: [
                  const Text('Tốc độ tua',
                      style: TextStyle(color: AppColors.textSecondary)),
                  const Spacer(),
                  for (final s in const [1, 5, 10])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: GestureDetector(
                        onTap: () => onSpeed(s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: speed == s
                                ? AppColors.lime
                                : AppColors.surfaceLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'x$s',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: speed == s
                                  ? AppColors.textOnLime
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
