import 'package:flutter/material.dart';

import '../../services/step_service.dart';
import '../run/run_tab.dart';
import 'home_tab.dart';
import 'placeholder_tab.dart';
import 'profile_tab.dart';

/// Khung chính với 5 tab ở thanh dưới.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Bắt đầu đếm bước (nếu đã có quyền Vận động)
    StepService.instance.start();
  }

  void _goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final tabs = [
      HomeTab(onStartRun: () => _goTo(1)),
      const RunTab(),
      const PlaceholderTab(
        title: 'Cung đường của tôi',
        icon: Icons.route_rounded,
        message: 'Lưu, lọc và chia sẻ cung đường\nthuộc giai đoạn 2.',
      ),
      const PlaceholderTab(
        title: 'Thử thách',
        icon: Icons.emoji_events_rounded,
        message: 'Chuỗi ngày, huy chương và bảng xếp hạng bạn bè\nthuộc giai đoạn 3.',
      ),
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
