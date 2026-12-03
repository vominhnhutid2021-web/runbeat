import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/saved_route.dart';

/// Danh sách "Cung đường của tôi". StorageService lưu xuống máy,
/// CloudSync đồng bộ lên Firestore.
class RouteStore extends ChangeNotifier {
  RouteStore._();
  static final RouteStore instance = RouteStore._();

  final List<SavedRoute> _routes = [];

  /// Id các cung đường vừa bị xóa — CloudSync dùng để xóa trên mây.
  final Set<String> pendingDeletes = {};

  /// Mới nhất đứng đầu.
  List<SavedRoute> get routes => List.unmodifiable(
      [..._routes]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  SavedRoute? byId(String id) {
    for (final r in _routes) {
      if (r.id == id) return r;
    }
    return null;
  }

  void load(List<SavedRoute> routes) {
    _routes
      ..clear()
      ..addAll(routes);
    notifyListeners();
  }

  void add(SavedRoute route) {
    _routes.add(route);
    notifyListeners();
  }

  void update(SavedRoute route) {
    final i = _routes.indexWhere((r) => r.id == route.id);
    if (i < 0) return;
    _routes[i] = route;
    notifyListeners();
  }

  void remove(String id) {
    _routes.removeWhere((r) => r.id == id);
    pendingDeletes.add(id);
    notifyListeners();
  }

  /// Thêm vài cung đường mẫu ở TP.HCM (tọa độ gần đúng) để thử nhanh.
  void addSamples() {
    final now = DateTime.now();
    final samples = [
      SavedRoute(
        id: 'sample_taodan',
        name: 'Vòng hồ Tao Đàn',
        type: RouteType.park,
        points: const [
          LatLng(10.77805, 106.69115),
          LatLng(10.77680, 106.69365),
          LatLng(10.77410, 106.69225),
          LatLng(10.77545, 106.68975),
          LatLng(10.77805, 106.69115),
        ],
        createdAt: now,
        sample: true,
      ),
      SavedRoute(
        id: 'sample_bachdang',
        name: 'Bờ sông Bạch Đằng',
        type: RouteType.river,
        points: const [
          LatLng(10.77735, 106.70610),
          LatLng(10.77580, 106.70690),
          LatLng(10.77420, 106.70745),
          LatLng(10.77260, 106.70760),
          LatLng(10.77120, 106.70735),
          LatLng(10.77260, 106.70760),
          LatLng(10.77420, 106.70745),
          LatLng(10.77580, 106.70690),
          LatLng(10.77735, 106.70610),
        ],
        createdAt: now.subtract(const Duration(minutes: 1)),
        sample: true,
      ),
      SavedRoute(
        id: 'sample_giadinh',
        name: 'Công viên Gia Định',
        type: RouteType.park,
        points: const [
          LatLng(10.81480, 106.67250),
          LatLng(10.81480, 106.67650),
          LatLng(10.81050, 106.67700),
          LatLng(10.81000, 106.67200),
          LatLng(10.81480, 106.67250),
        ],
        createdAt: now.subtract(const Duration(minutes: 2)),
        sample: true,
      ),
      SavedRoute(
        id: 'sample_nguyenhue',
        name: 'Phố đi bộ Nguyễn Huệ',
        type: RouteType.street,
        points: const [
          LatLng(10.77385, 106.70310),
          LatLng(10.77500, 106.70220),
          LatLng(10.77620, 106.70130),
          LatLng(10.77500, 106.70220),
          LatLng(10.77385, 106.70310),
        ],
        createdAt: now.subtract(const Duration(minutes: 3)),
        sample: true,
      ),
    ];
    for (final s in samples) {
      if (byId(s.id) == null) _routes.add(s);
    }
    notifyListeners();
  }
}
