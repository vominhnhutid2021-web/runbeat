import 'package:flutter/foundation.dart';

import '../models/run_models.dart';

/// Danh sách các buổi chạy đã lưu (được StorageService ghi xuống máy).
class RunHistory extends ChangeNotifier {
  RunHistory._();
  static final RunHistory instance = RunHistory._();

  final List<RunSession> _runs = [];

  /// Mới nhất đứng đầu.
  List<RunSession> get runs => List.unmodifiable(_runs.reversed);

  /// Tổng quãng đường (mét) trong tháng hiện tại.
  double get distanceThisMonth {
    final now = DateTime.now();
    return _runs
        .where((r) =>
            r.startTime.year == now.year && r.startTime.month == now.month)
        .fold(0.0, (sum, r) => sum + r.distance);
  }

  /// Nạp từ bộ nhớ máy lúc mở app (không phát thông báo lưu lại).
  void load(List<RunSession> runs) {
    _runs
      ..clear()
      ..addAll(runs..sort((a, b) => a.startTime.compareTo(b.startTime)));
    notifyListeners();
  }

  List<RunSession> get allOldestFirst => List.unmodifiable(_runs);

  void add(RunSession run) {
    _runs.add(run);
    notifyListeners();
  }

  void remove(String id) {
    _runs.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}
