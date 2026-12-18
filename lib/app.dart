import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/auth_controller.dart';
import 'state/providers.dart';
import 'ui/auth/auth_screen.dart';
import 'ui/feed/feed_screen.dart';
import 'ui/widgets/state_views.dart';

class PraigoApp extends ConsumerWidget {
  const PraigoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);

    return MaterialApp(
      title: 'PRAiGO Hangouts',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
        ),
      ),
      home: config.isConfigured
          ? const _AuthGate()
          : const MissingConfigScreen(),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () => const Scaffold(
        body: CenteredLoadingView(),
      ),
      error: (_, _) => const AuthScreen(),
      data: (user) => user == null ? const AuthScreen() : const FeedScreen(),
    );
  }
}
