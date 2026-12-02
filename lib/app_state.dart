import 'package:flutter/foundation.dart';

/// Mục tiêu người dùng chọn ở bước "Giới thiệu về bạn".
enum RunGoal {
  loseWeight('Giảm cân'),
  run5k('Chạy 5K'),
  run10k('Chạy 10K'),
  stayHealthy('Giữ sức khỏe');

  const RunGoal(this.label);
  final String label;
}

/// Trạng thái dùng chung của app. StorageService tự ghi xuống máy mỗi khi
/// trạng thái thay đổi. Giai đoạn sau sẽ đồng bộ thêm lên Firebase.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  /// Đã đi qua các màn mở đầu chưa (mở lại app sẽ vào thẳng trang chủ).
  bool onboarded = false;
  bool isGuest = true;
  String? name;
  String? email;

  double? heightCm;
  double? weightKg;
  DateTime? birthDate;
  RunGoal goal = RunGoal.run5k;

  int dailyStepGoal = 10000;

  /// Quyền đã cấp (giai đoạn sau sẽ gọi quyền thật của Android).
  final Map<String, bool> permissions = {
    'location': false,
    'activity': false,
    'health': false,
    'notification': false,
  };

  /// Độ dài bước đi bộ ước tính (mét) ≈ 0,415 × chiều cao.
  double get strideMeters =>
      heightCm == null ? 0.74 : heightCm! / 100 * 0.415;

  void setDailyStepGoal(int goal) {
    dailyStepGoal = goal;
    notifyListeners();
  }

  void completeOnboarding() {
    onboarded = true;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'isGuest': isGuest,
        'name': name,
        'email': email,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'birthDate': birthDate?.toIso8601String(),
        'goal': goal.name,
        'dailyStepGoal': dailyStepGoal,
        'permissions': permissions,
      };

  void loadJson(Map<String, dynamic> j) {
    onboarded = j['onboarded'] as bool? ?? false;
    isGuest = j['isGuest'] as bool? ?? true;
    name = j['name'] as String?;
    email = j['email'] as String?;
    heightCm = (j['heightCm'] as num?)?.toDouble();
    weightKg = (j['weightKg'] as num?)?.toDouble();
    final b = j['birthDate'] as String?;
    birthDate = b == null ? null : DateTime.tryParse(b);
    goal = RunGoal.values.firstWhere(
      (g) => g.name == j['goal'],
      orElse: () => RunGoal.run5k,
    );
    dailyStepGoal = (j['dailyStepGoal'] as num?)?.toInt() ?? 10000;
    final perms = j['permissions'] as Map<String, dynamic>?;
    perms?.forEach((k, v) => permissions[k] = v as bool);
    notifyListeners();
  }

  int? get age {
    if (birthDate == null) return null;
    final now = DateTime.now();
    var a = now.year - birthDate!.year;
    if (now.month < birthDate!.month ||
        (now.month == birthDate!.month && now.day < birthDate!.day)) {
      a--;
    }
    return a;
  }

  /// Nhịp tim tối đa ước tính theo công thức 220 - tuổi.
  int? get maxHeartRate => age == null ? null : 220 - age!;

  double? get bmi {
    if (heightCm == null || weightKg == null || heightCm == 0) return null;
    final m = heightCm! / 100;
    return weightKg! / (m * m);
  }

  void signIn({required String email, String? name}) {
    isGuest = false;
    this.email = email;
    if (name != null) this.name = name;
    notifyListeners();
  }

  void continueAsGuest() {
    isGuest = true;
    notifyListeners();
  }

  void saveProfile({
    double? heightCm,
    double? weightKg,
    DateTime? birthDate,
    required RunGoal goal,
  }) {
    this.heightCm = heightCm;
    this.weightKg = weightKg;
    this.birthDate = birthDate;
    this.goal = goal;
    notifyListeners();
  }

  void setPermission(String key, bool value) {
    permissions[key] = value;
    notifyListeners();
  }

  /// Đăng xuất: xóa thông tin cá nhân khỏi máy (đã có bản trên mây).
  void signOut() {
    onboarded = false;
    isGuest = true;
    name = null;
    email = null;
    heightCm = null;
    weightKg = null;
    birthDate = null;
    goal = RunGoal.run5k;
    dailyStepGoal = 10000;
    notifyListeners();
  }
}
