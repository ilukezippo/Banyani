import 'package:firebase_auth/firebase_auth.dart';

import '../domain/models.dart';

class AuthRepo {
  final FirebaseAuth auth;
  AuthRepo(this.auth);

  Stream<User?> get user => auth.userChanges();
  User? get current => auth.currentUser;

  Future<void> signUp(String email, String password, {String? name}) async {
    final cred = await auth.createUserWithEmailAndPassword(
        email: normEmail(email), password: password);
    if (name != null && name.trim().isNotEmpty) {
      await cred.user?.updateDisplayName(name.trim());
    }
    await cred.user?.sendEmailVerification();
  }

  Future<void> resendVerification() async =>
      auth.currentUser?.sendEmailVerification();

  /// Re-reads the user and refreshes the token so rules see email_verified.
  Future<bool> refreshVerified() async {
    final u = auth.currentUser;
    if (u == null) return false;
    await u.reload();
    final fresh = auth.currentUser;
    if (fresh?.emailVerified == true) await fresh!.getIdToken(true);
    return fresh?.emailVerified ?? false;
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
