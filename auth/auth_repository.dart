import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/enums.dart';
import 'app_user.dart';

/// Dilempar saat email bukan domain kampus yang diizinkan.
class EmailDomainException implements Exception {
  const EmailDomainException();

  String get message =>
      'Hanya email mahasiswa UNESA (${AppConfig.domainHint}) yang bisa dipakai.';

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Stream<AppUser?> watchUser(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return AppUser.fromMap(snap.id, data);
    });
  }

  Future<void> signIn({required String email, required String password}) async {
    // Dicek SEBELUM menghubungi Firebase supaya tidak sempat "masuk" sebentar.
    if (!AppConfig.isEmailAllowed(email)) throw const EmailDomainException();
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserPreference preference,
  }) async {
    if (!AppConfig.isEmailAllowed(email)) throw const EmailDomainException();

    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    await user.updateDisplayName(name.trim());

    await _db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'displayName': name.trim(),
      'email': email.trim().toLowerCase(),
      'faculty': null,
      'preference': preference.value,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> sendPasswordReset(String email) async {
    if (!AppConfig.isEmailAllowed(email)) throw const EmailDomainException();
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> updatePreference(String uid, UserPreference preference) {
    return _db.collection('users').doc(uid).update({
      'preference': preference.value,
    });
  }
}

/// Ubah error menjadi kalimat Indonesia yang ramah.
String authErrorMessage(Object error) {
  if (error is EmailDomainException) return error.message;
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'Format email belum benar.';
      case 'user-disabled':
        return 'Akun ini dinonaktifkan.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Coba masuk saja.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 8 karakter.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Coba lagi ya.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    return 'Terjadi kesalahan (${error.code}).';
  }
  return 'Terjadi kesalahan. Coba lagi ya.';
}
