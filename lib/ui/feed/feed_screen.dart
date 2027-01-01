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
    final user = ref.watch(currentUserProvider);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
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
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Ongoing'),
              Tab(text: 'Completed'),
              Tab(text: 'Cancelled'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _TabHangoutsView(
              provider: upcomingProvider,
              emptyMessage: 'Nothing happening soon. Start one!',
              emptyIcon: Icons.groups_outlined,
              onCreateTap: () => _openCreateScreen(context),
            ),
            _TabHangoutsView(
              provider: ongoingProvider,
              emptyMessage: 'Nothing live right now.',
              emptyIcon: Icons.bolt_outlined,
            ),
            _TabHangoutsView(
              provider: completedProvider,
              emptyMessage: 'No past hangouts yet.',
              emptyIcon: Icons.history,
            ),
            _TabHangoutsView(
              provider: cancelledProvider,
              emptyMessage: 'No cancelled hangouts',
              emptyIcon: Icons.cancel_outlined,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openCreateScreen(context),
          icon: const Icon(Icons.add),
          label: const Text('New hangout'),
        ),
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
      MaterialPageRoute<void>(builder: (_) => const CreateHangoutScreen()),
    );
  }
}

class _TabHangoutsView extends ConsumerWidget {
  const _TabHangoutsView({
    required this.provider,
    required this.emptyMessage,
    required this.emptyIcon,
    this.onCreateTap,
  });

  final Provider<AsyncValue<List<Hangout>>> provider;
  final String emptyMessage;
  final IconData emptyIcon;
  final VoidCallback? onCreateTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabAsync = ref.watch(provider);

    return tabAsync.when(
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
        emptyMessage: emptyMessage,
        emptyIcon: emptyIcon,
        onRefresh: () =>
            ref.read(hangoutsControllerProvider.notifier).refresh(),
        onCreateTap: onCreateTap,
      ),
    );
  }
}

class _FeedList extends StatelessWidget {
  const _FeedList({
    required this.hangouts,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.onRefresh,
    this.onCreateTap,
  });

  final List<Hangout> hangouts;
  final String emptyMessage;
  final IconData emptyIcon;
  final Future<void> Function() onRefresh;
  final VoidCallback? onCreateTap;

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
              emptyIcon,
              size: 56,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              emptyMessage,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (onCreateTap != null) ...[
              const SizedBox(height: 20),
              Center(
                child: FilledButton.tonalIcon(
                  onPressed: onCreateTap,
                  icon: const Icon(Icons.add),
                  label: const Text('New hangout'),
                ),
              ),
            ],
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
