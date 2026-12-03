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

  /// Số điện thoại (khi đăng nhập bằng SĐT), dạng +84...
  String? phone;

  /// Ảnh đại diện: ảnh JPEG nhỏ (~256 px) mã hóa base64, lưu cả trên Firestore.
  String? avatarBase64;

  /// Hoặc hình mẫu có sẵn (chỉ số trong AvatarPresets), dùng khi không có ảnh.
  int? avatarPreset;

  double? heightCm;
  double? weightKg;
  DateTime? birthDate;
  RunGoal goal = RunGoal.run5k;

  int dailyStepGoal = 10000;

  /// Bật giọng nói khi chạy (chỉ dẫn rẽ, báo mỗi km).
  bool voiceEnabled = true;

  /// Đọc thông báo mỗi khi chạy được 1 km.
  bool kmAnnouncements = true;

  void setVoice({bool? enabled, bool? kmAnnounce}) {
    if (enabled != null) voiceEnabled = enabled;
    if (kmAnnounce != null) kmAnnouncements = kmAnnounce;
    notifyListeners();
  }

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

  void setAvatar({String? base64, int? preset}) {
    avatarBase64 = base64;
    avatarPreset = base64 == null ? preset : null;
    notifyListeners();
  }

  /// Lưu các thay đổi từ màn "Chỉnh sửa hồ sơ".
  void updateProfile({
    required String name,
    double? heightCm,
    double? weightKg,
    DateTime? birthDate,
    required RunGoal goal,
    required int dailyStepGoal,
  }) {
    this.name = name;
    this.heightCm = heightCm;
    this.weightKg = weightKg;
    this.birthDate = birthDate;
    this.goal = goal;
    this.dailyStepGoal = dailyStepGoal;
    notifyListeners();
  }

  void setWeight(double kg) {
    weightKg = kg;
    notifyListeners();
  }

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
        'phone': phone,
        'avatar': avatarBase64,
        'avatarPreset': avatarPreset,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'birthDate': birthDate?.toIso8601String(),
        'goal': goal.name,
        'dailyStepGoal': dailyStepGoal,
        'voiceEnabled': voiceEnabled,
        'kmAnnouncements': kmAnnouncements,
        'permissions': permissions,
      };

  void loadJson(Map<String, dynamic> j) {
    onboarded = j['onboarded'] as bool? ?? false;
    isGuest = j['isGuest'] as bool? ?? true;
    name = j['name'] as String?;
    email = j['email'] as String?;
    phone = j['phone'] as String?;
    avatarBase64 = j['avatar'] as String?;
    avatarPreset = (j['avatarPreset'] as num?)?.toInt();
    heightCm = (j['heightCm'] as num?)?.toDouble();
    weightKg = (j['weightKg'] as num?)?.toDouble();
    final b = j['birthDate'] as String?;
    birthDate = b == null ? null : DateTime.tryParse(b);
    goal = RunGoal.values.firstWhere(
      (g) => g.name == j['goal'],
      orElse: () => RunGoal.run5k,
    );
    dailyStepGoal = (j['dailyStepGoal'] as num?)?.toInt() ?? 10000;
    voiceEnabled = j['voiceEnabled'] as bool? ?? true;
    kmAnnouncements = j['kmAnnouncements'] as bool? ?? true;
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

  void signIn({String? email, String? phone, String? name}) {
    isGuest = false;
    // chuỗi rỗng = tài khoản không có email (đăng nhập bằng số điện thoại)
    this.email = (email == null || email.isEmpty) ? null : email;
    if (phone != null && phone.isNotEmpty) this.phone = phone;
    if (name != null && name.isNotEmpty) this.name = name;
    notifyListeners();
  }

  /// Email hoặc số điện thoại để hiển thị dưới tên.
  String get contact {
    if (email != null && email!.isNotEmpty) return email!;
    if (phone != null && phone!.isNotEmpty) return phone!;
    return '';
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
    phone = null;
    avatarBase64 = null;
    avatarPreset = null;
    heightCm = null;
    weightKg = null;
    birthDate = null;
    goal = RunGoal.run5k;
    dailyStepGoal = 10000;
    notifyListeners();
  }
}
