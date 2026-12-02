/// Các hàm định dạng số liệu chạy bộ (kiểu Việt Nam: dấu phẩy thập phân).
class Fmt {
  Fmt._();

  /// 27:14 hoặc 1:02:03
  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  /// Pace (giây/km) → 5:39. Trả về --:-- khi chưa đủ dữ liệu.
  static String pace(double? secPerKm) {
    if (secPerKm == null || secPerKm.isNaN || secPerKm.isInfinite) {
      return '--:--';
    }
    if (secPerKm > 59 * 60) return '--:--'; // đứng yên
    final total = secPerKm.round();
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  /// Mét → "4,82"
  static String km(double meters, {int decimals = 2}) =>
      (meters / 1000).toStringAsFixed(decimals).replaceAll('.', ',');

  /// 6240 → "6.240"
  static String thousands(int n) => n.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );

  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// "Chạy sáng", "Chạy chiều"... theo giờ bắt đầu
  static String runName(DateTime start) {
    final h = start.hour;
    if (h < 11) return 'Chạy sáng';
    if (h < 14) return 'Chạy trưa';
    if (h < 18) return 'Chạy chiều';
    return 'Chạy tối';
  }
}
