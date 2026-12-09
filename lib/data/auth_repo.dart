import 'package:firebase_auth/firebase_auth.dart';

import '../domain/models.dart';

class AuthRepo {
  final FirebaseAuth auth;
  AuthRepo(this.auth);

  Stream<User?> get user => auth.authStateChanges();
  User? get current => auth.currentUser;

  Future<void> signUp(String email, String password, {String? name}) async {
    final cred = await auth.createUserWithEmailAndPassword(
        email: normEmail(email), password: password);
    if (name != null && name.trim().isNotEmpty) {
      await cred.user?.updateDisplayName(name.trim());
    }
  }

  Future<void> signIn(String email, String password) =>
      auth.signInWithEmailAndPassword(email: normEmail(email), password: password);

  Future<void> sendReset(String email) =>
      auth.sendPasswordResetEmail(email: normEmail(email));

  Future<void> signOut() => auth.signOut();
}

/// Maps Firebase auth error codes to a short message key used by the UI.
String authErrorKey(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-email':
        return 'errInvalidEmail';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'errWrongCredentials';
      case 'email-already-in-use':
        return 'errEmailInUse';
      case 'weak-password':
        return 'errWeakPassword';
      case 'network-request-failed':
        return 'errNetwork';
    }
  }
  return 'errGeneric';
}
