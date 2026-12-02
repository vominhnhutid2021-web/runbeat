import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../services/permission_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_buttons.dart';
import '../main/main_shell.dart';

/// Màn 5: Cấp quyền cho ứng dụng — bấm "Cho phép" sẽ hiện hộp thoại
/// xin quyền thật của Android.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  static const _items = [
    _PermissionItem(
      key: 'location',
      title: 'Vị trí',
      desc: 'Vẽ lộ trình, vẫn ghi khi tắt màn hình nhờ thông báo chạy nền.',
    ),
    _PermissionItem(
      key: 'activity',
      title: 'Vận động và bước chân',
      desc: 'Đếm bước cả ngày.',
    ),
    _PermissionItem(
      key: 'health',
      title: 'Sức khỏe',
      desc: 'Đồng bộ nhịp tim, calo, giấc ngủ qua Health Connect.',
    ),
    _PermissionItem(
      key: 'notification',
      title: 'Thông báo',
      desc: 'Hiện trạng thái chạy nền và nhắc nhở vận động.',
    ),
  ];

  final _state = AppState.instance;
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Đọc trạng thái quyền hiện tại từ hệ thống.
  Future<void> _refresh() async {
    final statuses = await PermissionService.currentStatuses();
    statuses.forEach(_state.setPermission);
  }

  Future<void> _request(_PermissionItem item) async {
    if (item.key == 'health') {
      // Health Connect làm ở giai đoạn 2
      _state.setPermission('health', true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Kết nối Health Connect sẽ thực hiện ở màn Sức khỏe.'),
      ));
      return;
    }
    if (_state.permissions[item.key] ?? false) return; // đã cấp

    setState(() => _busyKey = item.key);
    final granted = await PermissionService.requestByKey(context, item.key);
    _state.setPermission(item.key, granted);
    if (mounted) setState(() => _busyKey = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _state,
          builder: (context, _) => Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    const Text(
                      'Cấp quyền cho\nứng dụng',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mỗi quyền chỉ dùng cho tính năng\nnêu bên dưới.',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 28),
                    for (final item in _items) ...[
                      _PermissionCard(
                        item: item,
                        granted: _state.permissions[item.key] ?? false,
                        busy: _busyKey == item.key,
                        onTap: () => _request(item),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: PrimaryButton(
                  label: 'Hoàn tất',
                  onPressed: () {
                    _state.completeOnboarding();
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const MainShell()),
                      (route) => false, // xoá các màn mở đầu khỏi lịch sử
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionItem {
  const _PermissionItem({
    required this.key,
    required this.title,
    required this.desc,
  });
  final String key;
  final String title;
  final String desc;
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.item,
    required this.granted,
    required this.busy,
    required this.onTap,
  });

  final _PermissionItem item;
  final bool granted;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  item.desc,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: busy ? null : onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: granted ? AppColors.lime : Colors.transparent,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: granted ? AppColors.lime : AppColors.border,
                ),
              ),
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.lime),
                    )
                  : Text(
                      granted ? 'Đã cho phép' : 'Cho phép',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: granted
                            ? AppColors.textOnLime
                            : AppColors.textPrimary,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
