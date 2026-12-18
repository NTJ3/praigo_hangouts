import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auth_exceptions.dart';
import '../domain/auth_validator.dart';
import '../models/app_user.dart';
import 'hangouts_controller.dart';
import 'providers.dart';

enum AuthMode { signIn, createAccount }

class AuthFormState {
  const AuthFormState({
    this.mode = AuthMode.signIn,
    this.isSubmitting = false,
    this.obscurePassword = true,
    this.errors = const AuthValidationErrors(),
    this.errorMessage,
    this.infoMessage,
  });

  final AuthMode mode;
  final bool isSubmitting;
  final bool obscurePassword;
  final AuthValidationErrors errors;
  final String? errorMessage;
  final String? infoMessage;

  AuthFormState copyWith({
    AuthMode? mode,
    bool? isSubmitting,
    bool? obscurePassword,
    AuthValidationErrors? errors,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? infoMessage,
    bool clearInfoMessage = false,
  }) {
    return AuthFormState(
      mode: mode ?? this.mode,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      errors: errors ?? this.errors,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfoMessage ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

/// Reactive auth session stream backed by [AuthRepository].
final authStateProvider = StreamProvider<AppUser?>((ref) async* {
  final repository = ref.watch(authRepositoryProvider);
  yield repository.currentUser;
  yield* repository.authStateChanges();
});

/// Currently signed-in [AppUser], or `null` when signed out.
final currentUserProvider = Provider<AppUser?>((ref) {
  return ref.watch(authStateProvider).value;
});

/// Currently signed-in user's ID, or `null` when signed out.
final currentUserIdProvider = Provider<String?>((ref) {
  return ref.watch(currentUserProvider)?.id;
});

/// Handles email/password sign-in, account creation, guest sign-in, and sign-out.
class AuthController extends Notifier<AuthFormState> {
  @override
  AuthFormState build() => const AuthFormState();

  void setMode(AuthMode mode) {
    if (state.mode == mode || state.isSubmitting) return;
    state = state.copyWith(
      mode: mode,
      errors: const AuthValidationErrors(),
      clearErrorMessage: true,
      clearInfoMessage: true,
    );
  }

  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void clearEmailError() {
    if (state.errors.email == null &&
        state.errorMessage == null &&
        state.infoMessage == null) {
      return;
    }
    state = state.copyWith(
      clearErrorMessage: true,
      clearInfoMessage: true,
      errors: AuthValidationErrors(
        password: state.errors.password,
        confirmPassword: state.errors.confirmPassword,
      ),
    );
  }

  void clearPasswordError() {
    if (state.errors.password == null &&
        state.errorMessage == null &&
        state.infoMessage == null) {
      return;
    }
    state = state.copyWith(
      clearErrorMessage: true,
      clearInfoMessage: true,
      errors: AuthValidationErrors(
        email: state.errors.email,
        confirmPassword: state.errors.confirmPassword,
      ),
    );
  }

  void clearConfirmPasswordError() {
    if (state.errors.confirmPassword == null &&
        state.errorMessage == null &&
        state.infoMessage == null) {
      return;
    }
    state = state.copyWith(
      clearErrorMessage: true,
      clearInfoMessage: true,
      errors: AuthValidationErrors(
        email: state.errors.email,
        password: state.errors.password,
      ),
    );
  }

  Future<void> submit({
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    if (state.isSubmitting) return;

    final errors = state.mode == AuthMode.signIn
        ? AuthValidator.validateSignIn(email: email, password: password)
        : AuthValidator.validateSignUp(
            email: email,
            password: password,
            confirmPassword: confirmPassword,
          );

    if (!errors.isValid) {
      state = state.copyWith(
        errors: errors,
        clearErrorMessage: true,
        clearInfoMessage: true,
      );
      return;
    }

    state = state.copyWith(
      isSubmitting: true,
      errors: const AuthValidationErrors(),
      clearErrorMessage: true,
      clearInfoMessage: true,
    );

    final repository = ref.read(authRepositoryProvider);
    try {
      if (state.mode == AuthMode.signIn) {
        await repository.signIn(email.trim(), password);
        if (!ref.mounted) return;
        state = state.copyWith(isSubmitting: false);
      } else {
        final hasSession = await repository.signUp(email.trim(), password);
        if (!ref.mounted) return;
        state = state.copyWith(
          isSubmitting: false,
          infoMessage: hasSession
              ? null
              : 'Check your email to confirm your account.',
        );
      }
    } on AppAuthException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: const UnknownAuthException().message,
      );
    }
  }

  Future<void> continueAsGuest() async {
    if (state.isSubmitting) return;

    state = state.copyWith(
      isSubmitting: true,
      errors: const AuthValidationErrors(),
      clearErrorMessage: true,
      clearInfoMessage: true,
    );

    try {
      await ref.read(authRepositoryProvider).signInAsGuest();
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false);
    } on AppAuthException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: const UnknownAuthException().message,
      );
    }
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    if (!ref.mounted) return;
    ref.read(pendingHangoutIdsProvider.notifier).clear();
    ref.invalidate(hangoutsControllerProvider);
    state = const AuthFormState();
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthFormState>(AuthController.new);
