import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_user.dart';
import 'auth_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

final firestoreProvider =
    Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  );
});

/// Status login Firebase (null = belum login).
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// Data profil pengguna yang sedang login (dari Firestore `users/{uid}`).
final currentAppUserProvider = StreamProvider<AppUser?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(authRepositoryProvider).watchUser(user.uid);
});

/// UID pengguna yang sedang login ('' bila belum login).
final currentUserIdProvider = Provider<String>((ref) {
  return ref.watch(authStateProvider).value?.uid ?? '';
});

/// Nama tampilan pengguna yang sedang login.
final currentUserNameProvider = Provider<String>((ref) {
  final appUser = ref.watch(currentAppUserProvider).value;
  if (appUser != null && appUser.displayName.isNotEmpty) {
    return appUser.displayName;
  }
  final authName = ref.watch(authStateProvider).value?.displayName;
  return (authName == null || authName.isEmpty) ? 'Saya' : authName;
});
