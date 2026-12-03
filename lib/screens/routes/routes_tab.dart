import 'package:flutter/material.dart';

import '../../models/saved_route.dart';
import '../../services/route_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import 'route_detail_screen.dart';
import 'route_editor_screen.dart';
import 'route_widgets.dart';

/// Tab "Cung đường của tôi": danh sách, lọc theo loại, thêm mới.
class RoutesTab extends StatefulWidget {
  const RoutesTab({super.key});

  @override
  State<RoutesTab> createState() => _RoutesTabState();
}

class _RoutesTabState extends State<RoutesTab> {
  RouteType? _filter; // null = tất cả

  void _openEditor() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const RouteEditorScreen()),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: RouteStore.instance,
        builder: (context, _) {
          final all = RouteStore.instance.routes;
          final routes = _filter == null
              ? all
              : all.where((r) => r.type == _filter).toList();
          final totalKm = routes.fold<double>(0, (s, r) => s + r.distance);

          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 24, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Cung đường của tôi',
                            style: TextStyle(
                                fontSize: 26, fontWeight: FontWeight.w800)),
                      ),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.textOnLime,
                        ),
                        tooltip: 'Vẽ cung đường mới',
                        onPressed: _openEditor,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
              ),

              // Bộ lọc
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 64,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
                    children: [
                      _FilterChip(
                        label: 'Tất cả',
                        selected: _filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      for (final t in RouteType.values)
                        _FilterChip(
                          label: t.label,
                          icon: t.icon,
                          selected: _filter == t,
                          onTap: () => setState(() => _filter = t),
                        ),
                    ],
                  ),
                ),
              ),

              if (all.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(onDraw: _openEditor),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      '${routes.length} cung đường · tổng ${Fmt.km(totalKm, decimals: 1)} km',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ),
                if (routes.isEmpty)
                  const SliverPadding(
                    padding: EdgeInsets.all(24),
                    sliver: SliverToBoxAdapter(
                      child: Text('Chưa có cung đường nào thuộc loại này.',
                          style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  sliver: SliverList.separated(
                    itemCount: routes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 16),
                    itemBuilder: (context, i) => _RouteCard(route: routes[i]),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route});
  final SavedRoute route;

  @override
  Widget build(BuildContext context) {
    final gain = route.elevationGain;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => RouteDetailScreen(routeId: route.id)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 150,
              // IgnorePointer: chạm vào bản đồ nhỏ = mở chi tiết
              child: IgnorePointer(child: RouteMiniMap(route: route)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(route.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                      ),
                      if (route.sample)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Text('Mẫu',
                              style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12)),
                        ),
                      RouteTypeBadge(type: route.type),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    [
                      '${Fmt.km(route.distance)} km',
                      if (gain != null) 'Leo +${gain.round()} m',
                      if (route.isLoop) 'Vòng khép kín',
                    ].join(' · '),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: selected ? AppColors.lime : AppColors.surface,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      size: 16,
                      color: selected
                          ? AppColors.textOnLime
                          : AppColors.textSecondary),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color:
                        selected ? AppColors.textOnLime : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onDraw});
  final VoidCallback onDraw;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                  color: AppColors.surface, shape: BoxShape.circle),
              child: const Icon(Icons.route_rounded,
                  size: 48, color: AppColors.lime),
            ),
            const SizedBox(height: 20),
            const Text('Chưa có cung đường nào',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
              'Vẽ cung đường trên bản đồ, hoặc bấm "Lưu thành cung đường" '
              'ở màn tổng kết sau khi chạy.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.textOnLime,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              ),
              onPressed: onDraw,
              icon: const Icon(Icons.draw_rounded),
              label: const Text('Vẽ cung đường',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: RouteStore.instance.addSamples,
              child: const Text('Thêm cung đường mẫu ở TP.HCM',
                  style: TextStyle(color: AppColors.lime)),
            ),
          ],
        ),
      );
}
