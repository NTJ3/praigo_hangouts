import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:praigo_hangouts/domain/auth_exceptions.dart';
import 'package:praigo_hangouts/state/providers.dart';
import 'package:praigo_hangouts/ui/auth/auth_screen.dart';

import '../fakes/fake_auth_repository.dart';

void main() {
  Widget buildTestApp(FakeAuthRepository fakeAuth) {
    return ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(fakeAuth)],
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const AuthScreen(),
      ),
    );
  }

  testWidgets('tapping Continue as guest calls signInAsGuest once', (
    tester,
  ) async {
    final fakeAuth = FakeAuthRepository();
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(buildTestApp(fakeAuth));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Continue as guest'));
    await tester.pumpAndSettle();

    expect(fakeAuth.signInAsGuestCalls, 1);
  });

  testWidgets(
    'submitting Create account with short password shows error and does not call signUp',
    (tester) async {
      final fakeAuth = FakeAuthRepository();
      addTearDown(fakeAuth.dispose);

      await tester.pumpWidget(buildTestApp(fakeAuth));
      await tester.pumpAndSettle();

      // Switch segmented toggle to Create account.
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        'alex@campus.edu',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        '12345',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm password'),
        '12345',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(
        find.text('Password must be at least 6 characters.'),
        findsOneWidget,
      );
      expect(fakeAuth.signUpCalls, 0);
    },
  );

  testWidgets(
    'signUp without session shows email confirmation message inline',
    (tester) async {
      final fakeAuth = FakeAuthRepository(signUpCreatesSession: false);
      addTearDown(fakeAuth.dispose);

      await tester.pumpWidget(buildTestApp(fakeAuth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        'alex@campus.edu',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'secret1',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm password'),
        'secret1',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(fakeAuth.signUpCalls, 1);
      expect(
        find.text('Check your email to confirm your account.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('invalid credentials maps to friendly inline error', (
    tester,
  ) async {
    final fakeAuth = FakeAuthRepository()
      ..nextError = const InvalidCredentialsException();
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(buildTestApp(fakeAuth));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'alex@campus.edu',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'wrongpass',
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(fakeAuth.signInCalls, 1);
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });
}
