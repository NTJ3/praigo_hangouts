import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/auth_exceptions.dart';
import '../../domain/hangout_exceptions.dart';
import '../../models/app_user.dart';
import '../../models/hangout.dart';
import '../../state/auth_controller.dart';
import '../../state/feed_provider.dart';
import '../../state/hangouts_controller.dart';
import '../create/create_hangout_screen.dart';
import '../widgets/state_views.dart';
import 'hangout_card.dart';

enum _FeedMenuAction { signOut }

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        if (mounted) {
          unawaited(
            ref.read(hangoutsControllerProvider.notifier).silentRefresh(),
          );
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feedAsync = ref.watch(feedProvider);
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Happening soon'),
        actions: [
          if (user != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    _formatUserLabel(user),
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
            ),
          PopupMenuButton<_FeedMenuAction>(
            onSelected: (action) {
              if (action == _FeedMenuAction.signOut) {
                unawaited(_signOut());
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<_FeedMenuAction>(
                value: _FeedMenuAction.signOut,
                child: Text('Sign out'),
              ),
            ],
          ),
        ],
      ),
      body: feedAsync.when(
        loading: () => const CenteredLoadingView(),
        error: (error, _) {
          final message = error is HangoutException
              ? error.message
              : const UnknownHangoutException().message;
          return CenteredErrorView(
            title: "Couldn't load hangouts",
            message: message,
            onRetry: () {
              unawaited(ref.read(hangoutsControllerProvider.notifier).retry());
            },
          );
        },
        data: (hangouts) => _FeedList(
          hangouts: hangouts,
          onRefresh: () =>
              ref.read(hangoutsControllerProvider.notifier).refresh(),
          onCreateTap: () => _openCreateScreen(context),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateScreen(context),
        icon: const Icon(Icons.add),
        label: const Text('New hangout'),
      ),
    );
  }

  String _formatUserLabel(AppUser user) {
    if (!user.isGuest && user.email != null && user.email!.isNotEmpty) {
      return user.email!;
    }
    final suffix = user.id.length <= 4
        ? user.id
        : user.id.substring(user.id.length - 4);
    return 'Guest · $suffix';
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
    } on AppAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openCreateScreen(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CreateHangoutScreen(),
      ),
    );
  }
}

class _FeedList extends StatelessWidget {
  const _FeedList({
    required this.hangouts,
    required this.onRefresh,
    required this.onCreateTap,
  });

  final List<Hangout> hangouts;
  final Future<void> Function() onRefresh;
  final VoidCallback onCreateTap;

  @override
  Widget build(BuildContext context) {
    if (hangouts.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 96),
            Icon(
              Icons.groups_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'Nothing happening soon. Start one!',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Center(
              child: FilledButton.tonalIcon(
                onPressed: onCreateTap,
                icon: const Icon(Icons.add),
                label: const Text('New hangout'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: hangouts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => HangoutCard(hangout: hangouts[index]),
      ),
    );
  }
}
