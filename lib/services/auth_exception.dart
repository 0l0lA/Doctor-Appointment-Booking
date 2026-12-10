import 'package:firebase_auth/firebase_auth.dart';

/// An error from login, register, logout or reset password, with a message
/// that can be shown to the user as it is.
class AuthException implements Exception {
  /// A short code, for example `wrong-credentials` or `account-disabled`.
  final String code;

  /// A message the screens can show in a snackbar or under the form.
  final String message;

  const AuthException(this.code, this.message);

  /// Turns a Firebase Auth error into a clear message for the user.
  factory AuthException.fromFirebase(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return const AuthException(
          'invalid-email',
          'The email address is not valid.',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return const AuthException(
          'wrong-credentials',
          'The email or password is not correct.',
        );
      case 'email-already-in-use':
        return const AuthException(
          'email-already-in-use',
          'An account with this email already exists. Try to sign in.',
        );
      case 'weak-password':
        return const AuthException(
          'weak-password',
          'The password is too weak. Use at least 6 characters.',
        );
      case 'user-disabled':
        return AuthException.accountDisabled();
      case 'too-many-requests':
        return const AuthException(
          'too-many-requests',
          'Too many attempts. Please wait a moment and try again.',
        );
      case 'network-request-failed':
        return const AuthException(
          'network',
          'No internet connection. Check your connection and try again.',
        );
      case 'operation-not-allowed':
        return const AuthException(
          'operation-not-allowed',
          'Email sign-in is not enabled. Please contact the clinic.',
        );
      default:
        return AuthException(
          e.code,
          e.message ?? 'Something went wrong. Please try again.',
        );
    }
  }

  /// The admin deactivated this account (report A-005, US-029).
  factory AuthException.accountDisabled() => const AuthException(
    'account-disabled',
    'This account has been deactivated. Please contact the clinic.',
  );

  /// The user signed in on the wrong login screen, for example a patient
  /// on the doctor login (report figures 12 and 15).
  factory AuthException.wrongRole() => const AuthException(
    'wrong-role',
    'This account cannot sign in here. Please use the right login page.',
  );

  /// The Firebase Auth account exists but has no `users` document.
  factory AuthException.profileMissing() => const AuthException(
    'profile-missing',
    'Your account is not set up yet. Please contact the clinic.',
  );

  @override
  String toString() => 'AuthException($code): $message';
}
