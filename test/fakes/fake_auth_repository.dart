import 'dart:async';

import 'package:praigo_hangouts/data/auth_repository.dart';
import 'package:praigo_hangouts/domain/auth_exceptions.dart';
import 'package:praigo_hangouts/models/app_user.dart';

/// In-memory [AuthRepository] for unit and widget tests.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AppUser? initialUser, this.signUpCreatesSession = true})
    : _currentUser = initialUser;

  AppUser? _currentUser;
  bool signUpCreatesSession;
  AppAuthException? nextError;

  final StreamController<AppUser?> _controller =
      StreamController<AppUser?>.broadcast();

  int signInCalls = 0;
  int signUpCalls = 0;
  int signInAsGuestCalls = 0;
  int signOutCalls = 0;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> authStateChanges() => _controller.stream;

  @override
  Future<void> signIn(String email, String password) async {
    signInCalls++;
    _throwIfConfigured();
    _emit(AppUser(id: 'user_${email.hashCode}', email: email, isGuest: false));
  }

  @override
  Future<bool> signUp(String email, String password) async {
    signUpCalls++;
    _throwIfConfigured();
    if (signUpCreatesSession) {
      _emit(
        AppUser(id: 'user_${email.hashCode}', email: email, isGuest: false),
      );
    }
    return signUpCreatesSession;
  }

  @override
  Future<void> signInAsGuest() async {
    signInAsGuestCalls++;
    _throwIfConfigured();
    _emit(const AppUser(id: 'guest_a1b2', isGuest: true));
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _throwIfConfigured();
    _emit(null);
  }

  void _throwIfConfigured() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  void _emit(AppUser? user) {
    _currentUser = user;
    if (!_controller.isClosed) {
      _controller.add(user);
    }
  }

  void dispose() {
    _controller.close();
  }
}
