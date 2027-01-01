import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../domain/hangout_exceptions.dart';
import '../../models/hangout.dart';
import '../../state/auth_controller.dart';
import '../../state/hangouts_controller.dart';
import '../widgets/time_formatting.dart';

class HangoutDetailScreen extends ConsumerWidget {
  const HangoutDetailScreen({super.key, required this.hangoutId});

  final String hangoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tickerProvider);
    final now = ref.watch(clockProvider)();
    final currentUserId = ref.watch(currentUserIdProvider);
    final isPending = ref.watch(
      pendingHangoutIdsProvider.select((ids) => ids.contains(hangoutId)),
    );
    final hangouts = ref.watch(hangoutsControllerProvider).value;

    Hangout? hangout;
    if (hangouts != null) {
      for (final item in hangouts) {
        if (item.id == hangoutId) {
          hangout = item;
          break;
        }
      }
    }

    if (hangout == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hangout')),
        body: const Center(child: Text('This hangout is no longer available.')),
      );
    }

    final current = hangout;
    final status = current.status;
    final isStarting =
        status == HangoutStatus.upcoming && current.hasStarted(now);
    final isHosted = currentUserId != null && current.isHostedBy(currentUserId);
    final isJoined = currentUserId != null && current.isJoinedBy(currentUserId);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Hangout details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  current.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _StatusChip(status: status),
            ],
          ),
          if (status == HangoutStatus.ended) ...[
            const SizedBox(height: 6),
            Text(
              'Ended early by host',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.place_outlined,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(current.place, style: theme.textTheme.bodyLarge),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.schedule, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  formatTimeRange(current.startTime, current.endTime),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.group_outlined,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                status == HangoutStatus.upcoming
                    ? '${current.attendeeCount} going · ${formatSpotsLeft(current.spotsLeft)}'
                    : '${current.attendeeCount} going',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (status == HangoutStatus.upcoming && isHosted && !isStarting) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: isPending
                  ? null
                  : () => unawaited(
                      _confirmAction(
                        context,
                        title: 'Cancel hangout?',
                        message:
                            'Attendees will see that this hangout was cancelled.',
                        confirmLabel: 'Cancel hangout',
                        onConfirm: () => ref
                            .read(hangoutsControllerProvider.notifier)
                            .cancel(current.id),
                      ),
                    ),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              icon: isPending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cancel_outlined),
              label: const Text('Cancel hangout'),
            ),
          ],
          if (status == HangoutStatus.ongoing && isHosted) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: isPending
                  ? null
                  : () => unawaited(
                      _confirmAction(
                        context,
                        title: 'End hangout?',
                        message:
                            'This will mark the hangout as ended for all attendees.',
                        confirmLabel: 'End hangout',
                        onConfirm: () => ref
                            .read(hangoutsControllerProvider.notifier)
                            .end(current.id),
                      ),
                    ),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              icon: isPending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.stop_circle_outlined),
              label: const Text('End hangout'),
            ),
          ],
          if (status == HangoutStatus.upcoming && !isHosted && !isStarting) ...[
            const SizedBox(height: 20),
            _DetailMembershipButton(
              isJoined: isJoined,
              isFull: current.isFull,
              isPending: isPending,
              onJoin: () => _runAction(
                context,
                () => ref
                    .read(hangoutsControllerProvider.notifier)
                    .join(current.id),
              ),
              onLeave: () => _runAction(
                context,
                () => ref
                    .read(hangoutsControllerProvider.notifier)
                    .leave(current.id),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Attendees',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          for (final attendee in current.attendees)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                child: Text(
                  attendee.displayName.isEmpty
                      ? '?'
                      : attendee.displayName.substring(0, 1).toUpperCase(),
                ),
              ),
              title: Text(attendee.displayName),
              trailing: Wrap(
                spacing: 6,
                children: [
                  if (attendee.userId == current.creatorId)
                    const Chip(
                      label: Text('Host'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (attendee.userId == currentUserId)
                    const Chip(
                      label: Text('You'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() onConfirm,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _runAction(context, onConfirm);
  }

  Future<void> _runAction(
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final HangoutStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (String label, Color bg, Color fg) = switch (status) {
      HangoutStatus.upcoming => (
        'Upcoming',
        theme.colorScheme.secondaryContainer,
        theme.colorScheme.onSecondaryContainer,
      ),
      HangoutStatus.ongoing => (
        'Live',
        Colors.green.shade100,
        Colors.green.shade900,
      ),
      HangoutStatus.completed || HangoutStatus.ended => (
        'Completed',
        theme.colorScheme.surfaceContainerHighest,
        theme.colorScheme.onSurfaceVariant,
      ),
      HangoutStatus.cancelled => (
        'Cancelled',
        theme.colorScheme.errorContainer,
        theme.colorScheme.onErrorContainer,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DetailMembershipButton extends StatelessWidget {
  const _DetailMembershipButton({
    required this.isJoined,
    required this.isFull,
    required this.isPending,
    required this.onJoin,
    required this.onLeave,
  });

  final bool isJoined;
  final bool isFull;
  final bool isPending;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    if (isPending) {
      return const FilledButton(
        onPressed: null,
        child: SizedBox(
          width: 18,
          height: 18,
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
