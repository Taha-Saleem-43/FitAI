import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:fitai/features/auth/models/user.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  Stream<AppUser?> get user {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;
      try {
        final snapshot = await _database.ref('users/${firebaseUser.uid}').get();
        if (!snapshot.exists || snapshot.value == null) {
          return AppUser(uid: firebaseUser.uid, email: firebaseUser.email ?? '');
        }
        return AppUser.fromMap(Map<String, dynamic>.from(snapshot.value as Map));
      } catch (e) {
        debugPrint('AuthService: failed to load user profile from DB: $e');
        return AppUser(uid: firebaseUser.uid, email: firebaseUser.email ?? '');
      }
    });
  }

  AppUser? get currentUser {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) return null;
    return AppUser(uid: firebaseUser.uid, email: firebaseUser.email ?? '');
  }

  Future<String?> signUpWithEmailAndPassword(String email, String password) async {
    try {
      await _auth.createUserWithEmailAndPassword(email: email, password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Signup failed';
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signInWithEmailAndPassword(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Login failed';
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<String?> saveUserProfile(AppUser user) async {
    try {
      await _database.ref('users/${user.uid}').update(user.toMap());
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<AppUser?> loadUserProfile(String uid) async {
    try {
      final snapshot = await _database.ref('users/$uid').get();
      if (!snapshot.exists || snapshot.value == null) return null;
      return AppUser.fromMap(Map<String, dynamic>.from(snapshot.value as Map));
    } catch (e) {
      debugPrint('AuthService: loadUserProfile failed for uid $uid: $e');
      return null;
    }
  }
}