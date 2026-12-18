import '../models/app_user.dart';

/// Authentication contract for email/password and anonymous guest sessions.
abstract interface class AuthRepository {
  Stream<AppUser?> authStateChanges();

  AppUser? get currentUser;

  Future<void> signIn(String email, String password);

  /// Creates an account and returns `true` if an active session was created,
  /// or `false` if email confirmation is required first.
  Future<bool> signUp(String email, String password);

  Future<void> signInAsGuest();

  Future<void> signOut();
}
