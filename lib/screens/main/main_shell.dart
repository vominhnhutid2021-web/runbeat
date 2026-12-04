import 'package:flutter/material.dart';

import '../../services/home_widget_service.dart';
import '../../services/run_tracker.dart';
import '../../services/step_service.dart';
import '../challenges/challenges_tab.dart';
import '../routes/routes_tab.dart';
import '../run/run_tab.dart';
import 'home_tab.dart';
import 'profile_tab.dart';

/// Khung chính với 5 tab ở thanh dưới.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// Tab cần mở lại sau khi app được dựng lại (ví dụ lúc đổi theme).
  static int? restoreIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Vừa đổi theme (app được dựng lại) → quay về đúng tab đang xem
    _index = MainShell.restoreIndex ?? 0;
    MainShell.restoreIndex = null;
    // Bấm widget ngoài màn hình chính → mở đúng tab
    final launchTab = HomeWidgetService.openTab.value;
    if (launchTab != null) {
      _index = launchTab;
      HomeWidgetService.openTab.value = null;
    }
    HomeWidgetService.openTab.addListener(_onWidgetTab);
    // Bắt đầu đếm bước (nếu đã có quyền Vận động)
    StepService.instance.start();
  }

  @override
  void dispose() {
    HomeWidgetService.openTab.removeListener(_onWidgetTab);
    super.dispose();
  }

  void _onWidgetTab() {
    final tab = HomeWidgetService.openTab.value;
    if (tab == null) return;
    HomeWidgetService.openTab.value = null;
    // Đang chạy thì giữ nguyên màn hình chạy
    if (RunTracker.instance.isActive) return;
    if (!mounted) return;
    // Đóng các màn hình con đang mở (chi tiết, cài đặt...) rồi chuyển tab
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    });
    setState(() => _index = tab);
  }

  void _goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final tabs = [
      HomeTab(onStartRun: () => _goTo(1)),
      const RunTab(),
      const RoutesTab(),
      const ChallengesTab(),
      const ProfileTab(),
    ];

    return Scaffold(
      // IndexedStack giữ trạng thái từng tab khi chuyển qua lại
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Trang chủ',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_run_outlined),
            selectedIcon: Icon(Icons.directions_run_rounded),
            label: 'Chạy',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route_rounded),
            label: 'Cung đường',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events_rounded),
            label: 'Thử thách',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}
