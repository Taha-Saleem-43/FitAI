import 'package:crypto/crypto.dart';
import 'package:hive/hive.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/auth/models/user_adapter.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  static const String _userBoxName = 'users';
  static const String _currentUserKey = 'currentUser';
  late Box<AppUser> _userBox;
  late Box<String> _sessionBox;

  Future<void> initialize() async {
    // Register adapter
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(AppUserAdapter());
    }
    
    _userBox = await Hive.openBox<AppUser>(_userBoxName);
    _sessionBox = await Hive.openBox<String>('session');
  }

  // Get current user from session
  AppUser? get currentUser {
    final userEmail = _sessionBox.get(_currentUserKey);
    if (userEmail == null) return null;
    return _userBox.get(userEmail);
  }

  // Stream of auth state changes (poll every second)
  Stream<AppUser?> get user {
    return Stream.periodic(const Duration(milliseconds: 500), (_) => currentUser);
  }

  // Hash password using SHA256
  String _hashPassword(String password) {
    return sha256.convert(password.codeUnits).toString();
  }

  // Sign up with email and password
  Future<String?> signUpWithEmailAndPassword(String email, String password) async {
    try {
      // Check if user already exists
      if (_userBox.containsKey(email)) {
        return 'Email already registered';
      }

      // Validate email format
      if (!email.contains('@')) {
        return 'Invalid email format';
      }

      // Validate password
      if (password.length < 6) {
        return 'Password must be at least 6 characters';
      }

      // Create new user
      final hashedPassword = _hashPassword(password);
      final user = AppUser(
        uid: email,
        email: email,
        displayName: null,
      );

      // Store user with hashed password as key
      await _userBox.put(email, user);
      await _sessionBox.put('${email}_password', hashedPassword);

      // Set as current user
      await _sessionBox.put(_currentUserKey, email);

      return null; // Success
    } catch (e) {
      return 'Sign up failed: ${e.toString()}';
    }
  }

  // Sign in with email and password
  Future<String?> signInWithEmailAndPassword(String email, String password) async {
    try {
      // Check if user exists
      if (!_userBox.containsKey(email)) {
        return 'User not found';
      }

      // Verify password
      final hashedPassword = _hashPassword(password);
      final storedPassword = _sessionBox.get('${email}_password');

      if (storedPassword != hashedPassword) {
        return 'Incorrect password';
      }

      // Set as current user
      await _sessionBox.put(_currentUserKey, email);

      return null; // Success
    } catch (e) {
      return 'Sign in failed: ${e.toString()}';
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _sessionBox.delete(_currentUserKey);
    } catch (e) {
        debugPrint('Sign out error: $e');
    }
  }
}