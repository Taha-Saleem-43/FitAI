import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/auth/services/auth_service.dart';

// Singleton instance
late AuthService _authService;

Future<void> initializeAuthService() async {
  _authService = AuthService();
  await _authService.initialize();
}

final authServiceProvider = Provider<AuthService>((ref) {
  return _authService;
});

final authProvider = StateNotifierProvider<AuthNotifier, AppUser?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return AuthNotifier(authService);
});

class AuthNotifier extends StateNotifier<AppUser?> {
  final AuthService _authService;

  AuthNotifier(this._authService) : super(_authService.currentUser) {
    _authService.user.listen((user) {
      state = user;
    });
  }

  Future<String?> signUp(String email, String password) async {
    final error = await _authService.signUpWithEmailAndPassword(email, password);
    // Do NOT log in automatically after signup
    return error;
  }

  Future<String?> signIn(String email, String password) async {
    final error = await _authService.signInWithEmailAndPassword(email, password);
    if (error == null) {
      state = _authService.currentUser;
    }
    return error;
  }

  Future<void> signOut() async {
    await _authService.signOut();
    state = null;
  }
}