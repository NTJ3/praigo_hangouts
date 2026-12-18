import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/auth_exceptions.dart';
import '../models/app_user.dart';
import 'auth_repository.dart';

/// Supabase-backed implementation of [AuthRepository].
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  Stream<AppUser?> authStateChanges() {
    return _client.auth.onAuthStateChange.map(
      (state) => _mapUser(state.session?.user),
    );
  }

  @override
  AppUser? get currentUser => _mapUser(_client.auth.currentUser);

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      debugPrint('AUTH ERROR: ${e.runtimeType}: $e');
      throw mapAuthError(e);
    }
  }

  @override
  Future<bool> signUp(String email, String password) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      return response.session != null;
    } catch (e) {
      debugPrint('AUTH ERROR: ${e.runtimeType}: $e');
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> signInAsGuest() async {
    try {
      await _client.auth.signInAnonymously();
    } catch (e) {
      debugPrint('AUTH ERROR: ${e.runtimeType}: $e');
      throw mapAuthError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      debugPrint('AUTH ERROR: ${e.runtimeType}: $e');
      throw mapAuthError(e);
    }
  }

  AppUser? _mapUser(User? user) {
    if (user == null) return null;
    final email = user.email;
    return AppUser(
      id: user.id,
      email: email,
      isGuest: user.isAnonymous || email == null || email.isEmpty,
    );
  }
}

/// Maps Supabase [AuthException] and network errors to [AppAuthException].
AppAuthException mapAuthError(Object error) {
  if (error is AppAuthException) {
    return error;
  }

  final rawError = '${error.runtimeType}: $error';

  if (error is AuthRetryableFetchException ||
      error is SocketException ||
      error is TimeoutException ||
      error is HttpException ||
      error is HandshakeException ||
      error.runtimeType.toString().contains('ClientException')) {
    return AuthNetworkException(rawError: rawError);
  }

  if (error is AuthException) {
    final code = error.code?.toLowerCase() ?? '';
    final message = error.message.toLowerCase();

    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials') ||
        message.contains('invalid credentials')) {
      return InvalidCredentialsException(rawError: rawError);
    }

    if (code == 'user_already_exists' ||
        code == 'email_exists' ||
        message.contains('already registered') ||
        message.contains('already exists')) {
      return UserAlreadyRegisteredException(rawError: rawError);
    }

    if (code == 'weak_password' ||
        (message.contains('password') &&
            (message.contains('at least 6') || message.contains('weak')))) {
      return WeakPasswordException(rawError: rawError);
    }

    return UnknownAuthException(rawError: rawError);
  }

  return UnknownAuthException(rawError: rawError);
}
