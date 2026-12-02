import 'package:firebase_auth/firebase_auth.dart';

import '../app_state.dart';
import 'cloud_sync.dart';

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
      email: user.email ?? '',
      name: user.displayName,
    );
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

  static Future<void> logout() async {
    await CloudSync.instance.onSignedOut();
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
      case 'email-already-in-use':
        return 'Email này đã được đăng ký. Hãy đăng nhập.';
      case 'weak-password':
        return 'Mật khẩu quá yếu, hãy dùng tối thiểu 8 ký tự.';
      case 'too-many-requests':
        return 'Bạn thử quá nhiều lần. Vui lòng đợi một lát rồi thử lại.';
      case 'network-request-failed':
        return 'Không có kết nối mạng.';
      case 'operation-not-allowed':
        return 'Chưa bật đăng nhập Email/Mật khẩu trong Firebase Console.';
      default:
        return 'Có lỗi xảy ra (${e.code}). Vui lòng thử lại.';
    }
  }
}
