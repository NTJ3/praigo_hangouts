import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../domain/hangout_validator.dart';
import '../../state/create_hangout_controller.dart';
import '../widgets/time_formatting.dart';

class CreateHangoutScreen extends ConsumerStatefulWidget {
  const CreateHangoutScreen({super.key});

  @override
  ConsumerState<CreateHangoutScreen> createState() =>
      _CreateHangoutScreenState();
}

class _CreateHangoutScreenState extends ConsumerState<CreateHangoutScreen> {
  final _titleController = TextEditingController();
  final _placeController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(createHangoutControllerProvider);
    final controller = ref.read(createHangoutControllerProvider.notifier);
    final now = ref.watch(clockProvider)();
    final theme = Theme.of(context);

    final isTomorrow =
        formState.startTime.day != now.day ||
        formState.startTime.month != now.month ||
        formState.startTime.year != now.year;
    final formattedStart = DateFormat.jm().format(formState.startTime);
    final startPreview = isTomorrow
        ? '$formattedStart (tomorrow)'
        : formattedStart;

    return Scaffold(
      appBar: AppBar(title: const Text('New hangout')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _titleController,
              enabled: !formState.isSubmitting,
              maxLength: HangoutValidator.maxTitleLength,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'What are you doing?',
                hintText: 'Coffee walk, board games, ramen...',
                border: const OutlineInputBorder(),
                errorText: formState.errors.title,
              ),
              onChanged: (_) => controller.clearTitleError(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _placeController,
              enabled: !formState.isSubmitting,
              maxLength: HangoutValidator.maxPlaceLength,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Where?',
                hintText: 'Blue Bottle on 2nd St',
                prefixIcon: const Icon(Icons.place_outlined),
                border: const OutlineInputBorder(),
                errorText: formState.errors.place,
              ),
              onChanged: (_) => controller.clearPlaceError(),
            ),
            const SizedBox(height: 16),
            Text('Start time', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in const [
                  (minutes: 15, label: 'In 15 min'),
                  (minutes: 30, label: 'In 30 min'),
                  (minutes: 60, label: 'In 1 hour'),
                ])
                  ChoiceChip(
                    label: Text(option.label),
                    selected: formState.selectedQuickMinutes == option.minutes,
                    onSelected: formState.isSubmitting
                        ? null
                        : (_) => controller.selectQuickMinutes(option.minutes),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.access_time, size: 18),
                  label: const Text('Pick time'),
                  onPressed: formState.isSubmitting
                      ? null
                      : () => unawaited(_pickCustomTime(formState.startTime)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Starts at $startPreview',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (formState.errors.startTime != null) ...[
              const SizedBox(height: 4),
              Text(
                formState.errors.startTime!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text('Duration', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in const [
                  (minutes: 15, label: '15 min'),
                  (minutes: 30, label: '30 min'),
                  (minutes: 60, label: '1 h'),
                  (minutes: 120, label: '2 h'),
                ])
                  ChoiceChip(
                    label: Text(option.label),
                    selected:
                        !formState.hasCustomEndTime &&
                        formState.durationMinutes == option.minutes,
                    onSelected: formState.isSubmitting
                        ? null
                        : (_) =>
                              controller.selectDurationMinutes(option.minutes),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.access_time, size: 18),
                  label: const Text('Pick end time'),
                  onPressed: formState.isSubmitting
                      ? null
                      : () => unawaited(_pickCustomEndTime(formState.endTime)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Ends ${formatEndTime(formState.endTime)} · ${formatDurationLabel(formState.durationMinutes)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (formState.errors.durationMinutes != null) ...[
              const SizedBox(height: 4),
              Text(
                formState.errors.durationMinutes!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Max people', style: theme.textTheme.titleSmall),
                      Text(
                        'Includes you as host (2–50)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Decrease max people',
                  onPressed:
                      formState.isSubmitting ||
                          formState.maxPeople <= HangoutValidator.minPeople
                      ? null
                      : controller.decrementMaxPeople,
                  icon: const Icon(Icons.remove),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    '${formState.maxPeople}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Increase max people',
                  onPressed:
                      formState.isSubmitting ||
                          formState.maxPeople >= HangoutValidator.maxPeopleLimit
                      ? null
                      : controller.incrementMaxPeople,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (formState.errors.maxPeople != null) ...[
              const SizedBox(height: 4),
              Text(
                formState.errors.maxPeople!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (formState.serverError != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  formState.serverError!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: formState.isSubmitting
                  ? null
                  : () => unawaited(_submit()),
              child: formState.isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Post hangout'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCustomTime(DateTime currentSelection) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(currentSelection),
    );
    if (!mounted || picked == null) return;
    ref
        .read(createHangoutControllerProvider.notifier)
        .selectPickedTime(hour: picked.hour, minute: picked.minute);
  }

  Future<void> _pickCustomEndTime(DateTime currentEnd) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(currentEnd),
    );
    if (!mounted || picked == null) return;
    ref
        .read(createHangoutControllerProvider.notifier)
        .selectPickedEndTime(hour: picked.hour, minute: picked.minute);
  }

  Future<void> _submit() async {
    final ok = await ref
        .read(createHangoutControllerProvider.notifier)
        .submit(title: _titleController.text, place: _placeController.text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    }
  }
}
