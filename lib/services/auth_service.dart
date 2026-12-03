import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../app_state.dart';
import 'cloud_sync.dart';
import 'friends_service.dart';

/// Lỗi đăng nhập/đăng ký đã dịch sang tiếng Việt để hiện cho người dùng.
class AuthError implements Exception {
  AuthError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Đăng ký, đăng nhập, quên mật khẩu, đăng xuất bằng Firebase Authentication.
class AuthService {
  AuthService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static User? get currentUser => _auth.currentUser;
  static bool get isSignedIn => _auth.currentUser != null;

  /// Gọi lúc mở app: nếu còn phiên đăng nhập cũ thì cập nhật AppState.
  static void restoreSession() {
    final user = _auth.currentUser;
    if (user == null) return;
    AppState.instance.signIn(
      email: user.email,
      phone: user.phoneNumber,
      name: user.displayName,
    );
    // cập nhật km tuần lên bảng xếp hạng (không cần chờ)
    FriendsService.instance.onSignedIn();
  }

  static Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await cred.user?.updateDisplayName(name);
      AppState.instance.signIn(email: email, name: name);
      // Dữ liệu đã có lúc dùng thử sẽ được đưa lên tài khoản mới
      await CloudSync.instance.onSignedIn();
      FriendsService.instance.onSignedIn();
    } on FirebaseAuthException catch (e) {
      throw AuthError(_translate(e));
    }
  }

  static Future<void> login({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      AppState.instance.signIn(
        email: cred.user?.email ?? email,
        name: cred.user?.displayName,
      );
      // Tải hồ sơ + lịch sử chạy từ mây về máy
      await CloudSync.instance.onSignedIn();
      FriendsService.instance.onSignedIn();
    } on FirebaseAuthException catch (e) {
      throw AuthError(_translate(e));
    }
  }

  static Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.setLanguageCode('vi'); // email khôi phục bằng tiếng Việt
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw AuthError(_translate(e));
    }
  }

  /// Tài khoản có mật khẩu (đăng ký bằng email) → mới đổi mật khẩu được.
  /// Tài khoản Google không có mật khẩu RunBeat.
  static bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ??
          false;

  // ===================== Đăng nhập bằng Google =====================

  static bool _googleReady = false;

  /// Đăng nhập bằng tài khoản Google.
  /// Trả về true nếu là tài khoản mới, null nếu người dùng bấm hủy.
  static Future<bool?> signInWithGoogle() async {
    try {
      final google = GoogleSignIn.instance;
      if (!_googleReady) {
        // Đọc cấu hình từ google-services.json (cần có OAuth client của web)
        await google.initialize();
        _googleReady = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw AuthError('Không lấy được thông tin tài khoản Google.');
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      return await _signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
        throw AuthError('Cấu hình Google chưa đúng: kiểm tra SHA-1 và tải lại '
            'google-services.json sau khi bật Google trong Firebase.');
      }
      throw AuthError('Đăng nhập Google thất bại (${e.code.name}).');
    }
  }

  static Future<bool> _signInWithCredential(AuthCredential credential) async {
    try {
      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      AppState.instance.signIn(
        email: user?.email,
        phone: user?.phoneNumber,
        name: user?.displayName,
      );
      await CloudSync.instance.onSignedIn();
      FriendsService.instance.onSignedIn();
      return result.additionalUserInfo?.isNewUser ?? false;
    } on FirebaseAuthException catch (e) {
      throw AuthError(_translate(e));
    }
  }

  /// Đổi tên hiển thị trên tài khoản Firebase.
  static Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.updateDisplayName(name);
    } on FirebaseAuthException catch (e) {
      throw AuthError(_translate(e));
    }
  }

  /// Đổi mật khẩu: Firebase yêu cầu xác thực lại bằng mật khẩu hiện tại.
  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw AuthError('Bạn chưa đăng nhập.');
    }
    try {
      final cred = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthError(_translate(e));
    }
  }

  static Future<void> logout() async {
    FriendsService.instance.onSignedOut();
    await CloudSync.instance.onSignedOut();
    // Đăng xuất cả Google để lần sau được chọn lại tài khoản
    if (_googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _auth.signOut();
    AppState.instance.signOut();
  }

  /// Dịch mã lỗi Firebase sang câu dễ hiểu.
  static String _translate(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Email không hợp lệ.';
      case 'user-disabled':
        return 'Tài khoản này đã bị khóa.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Email hoặc mật khẩu không đúng.';
      case 'missing-password':
        return 'Vui lòng nhập mật khẩu.';
      case 'email-already-in-use':
        return 'Email này đã được đăng ký. Hãy đăng nhập.';
      case 'weak-password':
        return 'Mật khẩu quá yếu, hãy dùng tối thiểu 8 ký tự.';
      case 'too-many-requests':
        return 'Bạn thử quá nhiều lần. Vui lòng đợi một lát rồi thử lại.';
      case 'network-request-failed':
        return 'Không có kết nối mạng.';
      case 'account-exists-with-different-credential':
        return 'Email này đã đăng ký bằng mật khẩu. Hãy đăng nhập bằng email '
            'và mật khẩu.';
      case 'requires-recent-login':
        return 'Vui lòng đăng xuất rồi đăng nhập lại để thực hiện thao tác này.';
      case 'operation-not-allowed':
        return 'Phương thức đăng nhập này chưa được bật trong Firebase Console '
            '(Authentication → Méthode de connexion).';
      default:
        return 'Có lỗi xảy ra (${e.code}). Vui lòng thử lại.';
    }
  }
}
