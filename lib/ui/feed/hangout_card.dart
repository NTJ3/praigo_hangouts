import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../domain/hangout_exceptions.dart';
import '../../models/hangout.dart';
import '../../state/auth_controller.dart';
import '../../state/hangouts_controller.dart';
import '../detail/hangout_detail_screen.dart';
import '../widgets/time_formatting.dart';

class HangoutCard extends ConsumerWidget {
  const HangoutCard({super.key, required this.hangout});

  final Hangout hangout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tickerProvider);
    final now = ref.watch(clockProvider)();
    final currentUserId = ref.watch(currentUserIdProvider);
    final isPending = ref.watch(
      pendingHangoutIdsProvider.select((ids) => ids.contains(hangout.id)),
    );

    final theme = Theme.of(context);
    final status = hangout.status;
    final isStarting =
        status == HangoutStatus.upcoming && hangout.hasStarted(now);
    final isHosted = currentUserId != null && hangout.isHostedBy(currentUserId);
    final isJoined = currentUserId != null && hangout.isJoinedBy(currentUserId);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetails(context, status: status, isJoined: isJoined),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      hangout.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (status == HangoutStatus.upcoming && !isStarting)
                    _SpotsChip(spotsLeft: hangout.spotsLeft)
                  else if (status == HangoutStatus.ongoing)
                    _GoingChip(count: hangout.attendeeCount),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      hangout.place,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.schedule,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      switch (status) {
                        HangoutStatus.upcoming =>
                          isStarting
                              ? 'Starting…'
                              : formatStartTime(hangout.startTime, now: now),
                        HangoutStatus.ongoing =>
                          'Live now · ends ${formatEndTime(hangout.endTime)}',
                        HangoutStatus.completed ||
                        HangoutStatus.ended ||
                        HangoutStatus.cancelled => formatTimeRange(
                          hangout.startTime,
                          hangout.endTime,
                        ),
                      },
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  switch (status) {
                    HangoutStatus.upcoming =>
                      isStarting
                          ? const SizedBox.shrink()
                          : _ActionControl(
                              isHosted: isHosted,
                              isJoined: isJoined,
                              isFull: hangout.isFull,
                              isPending: isPending,
                              onJoin: () => _handleMembershipAction(
                                context,
                                () => ref
                                    .read(hangoutsControllerProvider.notifier)
                                    .join(hangout.id),
                              ),
                              onLeave: () => _handleMembershipAction(
                                context,
                                () => ref
                                    .read(hangoutsControllerProvider.notifier)
                                    .leave(hangout.id),
                              ),
                            ),
                    HangoutStatus.ongoing => const SizedBox.shrink(),
                    HangoutStatus.completed ||
                    HangoutStatus.ended => const Chip(
                      label: Text('Completed'),
                      visualDensity: VisualDensity.compact,
                    ),
                    HangoutStatus.cancelled => Chip(
                      label: Text(
                        'Cancelled',
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      backgroundColor: theme.colorScheme.errorContainer,
                      visualDensity: VisualDensity.compact,
                    ),
                  },
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDetails(
    BuildContext context, {
    required HangoutStatus status,
    required bool isJoined,
  }) {
    final isClosed =
        status == HangoutStatus.completed ||
        status == HangoutStatus.ended ||
        status == HangoutStatus.cancelled;
    if (isClosed && !isJoined) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Only people who joined this hangout can open it.'),
          ),
        );
      return;
    }

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HangoutDetailScreen(hangoutId: hangout.id),
      ),
    );
  }

  Future<void> _handleMembershipAction(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on HangoutException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class _SpotsChip extends StatelessWidget {
  const _SpotsChip({required this.spotsLeft});

  final int spotsLeft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color background;
    final Color foreground;

    if (spotsLeft <= 0) {
      background = theme.colorScheme.surfaceContainerHighest;
      foreground = theme.colorScheme.onSurfaceVariant;
    } else if (spotsLeft == 1) {
      background = Colors.amber.shade100;
      foreground = Colors.orange.shade900;
    } else {
      background = theme.colorScheme.secondaryContainer;
      foreground = theme.colorScheme.onSecondaryContainer;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        formatSpotsLeft(spotsLeft),
        style: theme.textTheme.labelMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GoingChip extends StatelessWidget {
  const _GoingChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.shade100,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        '$count going',
        style: theme.textTheme.labelMedium?.copyWith(
          color: Colors.green.shade900,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ActionControl extends StatelessWidget {
  const _ActionControl({
    required this.isHosted,
    required this.isJoined,
    required this.isFull,
    required this.isPending,
    required this.onJoin,
    required this.onLeave,
  });

  final bool isHosted;
  final bool isJoined;
  final bool isFull;
  final bool isPending;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    if (isHosted) {
      return const Chip(
        label: Text('Hosting'),
        visualDensity: VisualDensity.compact,
      );
    }

    if (isPending) {
      return FilledButton(
        onPressed: null,
        child: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    if (isJoined) {
      return OutlinedButton(onPressed: onLeave, child: const Text('Leave'));
    }

    if (isFull) {
      return const FilledButton(onPressed: null, child: Text('Full'));
    }

    return FilledButton(onPressed: onJoin, child: const Text('Join'));
  }
}
