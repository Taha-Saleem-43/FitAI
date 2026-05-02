import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/auth/services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

final authStateProvider = StreamProvider<AppUser?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.user;
});

final authProvider = StateNotifierProvider<AuthNotifier, AppUser?>((ref) {
  final authService = ref.watch(authServiceProvider);
  final notifier = AuthNotifier(authService);
  ref.listen<AsyncValue<AppUser?>>(authStateProvider, (previous, next) {
    next.whenData((user) {
      notifier.updateUser(user);
    });
  });
  return notifier;
});

class AuthNotifier extends StateNotifier<AppUser?> {
  final AuthService _authService;

  AuthNotifier(this._authService) : super(null);

  void updateUser(AppUser? user) {
    state = user;
  }

  Future<String?> signUp(String email, String password) async {
    final error = await _authService.signUpWithEmailAndPassword(email, password);
    if (error == null) {
      state = _authService.currentUser;
    }
    return error;
  }

  Future<String?> signIn(String email, String password) async {
    final error = await _authService.signInWithEmailAndPassword(email, password);
    if (error == null) {
      state = _authService.currentUser;
    }
    return error;
  }

  Future<String?> saveProfile(AppUser user) async {
    final error = await _authService.saveUserProfile(user);
    if (error == null) {
      state = user;
    }
    return error;
  }

  Future<void> signOut() async {
    await _authService.signOut();
    state = null;
  }
}

/// A [ChangeNotifier] that calls [notifyListeners] whenever [authProvider]
/// changes, so GoRouter's [refreshListenable] can trigger redirect re-evaluation
/// in response to login / logout events.
class RouterNotifier extends ChangeNotifier {
  late final ProviderSubscription<AppUser?> _subscription;

  RouterNotifier(Ref ref) {
    _subscription = ref.listen<AppUser?>(authProvider, (_, __) => notifyListeners());
  }

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final routerNotifierProvider = ChangeNotifierProvider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});