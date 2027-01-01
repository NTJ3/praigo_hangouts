import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clock.dart';
import '../domain/hangout_exceptions.dart';
import '../domain/hangout_validator.dart';
import '../models/new_hangout.dart';
import 'hangouts_controller.dart';
import 'providers.dart';

class CreateHangoutState {
  const CreateHangoutState({
    required this.startTime,
    this.selectedQuickMinutes = 30,
    this.durationMinutes = 60,
    this.hasCustomEndTime = false,
    this.maxPeople = 4,
    this.isSubmitting = false,
    this.errors = const HangoutValidationErrors(),
    this.serverError,
  });

  final DateTime startTime;
  final int? selectedQuickMinutes;
  final int durationMinutes;
  final bool hasCustomEndTime;
  final int maxPeople;
  final bool isSubmitting;
  final HangoutValidationErrors errors;
  final String? serverError;

  DateTime get endTime => startTime.add(Duration(minutes: durationMinutes));

  CreateHangoutState copyWith({
    DateTime? startTime,
    int? selectedQuickMinutes,
    bool clearQuickMinutes = false,
    int? durationMinutes,
    bool? hasCustomEndTime,
    int? maxPeople,
    bool? isSubmitting,
    HangoutValidationErrors? errors,
    String? serverError,
    bool clearServerError = false,
  }) {
    return CreateHangoutState(
      startTime: startTime ?? this.startTime,
      selectedQuickMinutes: clearQuickMinutes
          ? null
          : (selectedQuickMinutes ?? this.selectedQuickMinutes),
      durationMinutes: durationMinutes ?? this.durationMinutes,
      hasCustomEndTime: hasCustomEndTime ?? this.hasCustomEndTime,
      maxPeople: maxPeople ?? this.maxPeople,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errors: errors ?? this.errors,
      serverError: clearServerError ? null : (serverError ?? this.serverError),
    );
  }
}

/// Manages form state, validation, and submission for creating a hangout.
class CreateHangoutController extends Notifier<CreateHangoutState> {
  @override
  CreateHangoutState build() {
    final now = ref.read(clockProvider)();
    return CreateHangoutState(
      startTime: now.add(const Duration(minutes: 30)),
      selectedQuickMinutes: 30,
      durationMinutes: 60,
      maxPeople: 4,
    );
  }

  void selectQuickMinutes(int minutes) {
    final now = ref.read(clockProvider)();
    state = state.copyWith(
      startTime: now.add(Duration(minutes: minutes)),
      selectedQuickMinutes: minutes,
      clearServerError: true,
      errors: HangoutValidationErrors(
        title: state.errors.title,
        place: state.errors.place,
        maxPeople: state.errors.maxPeople,
        durationMinutes: state.errors.durationMinutes,
      ),
    );
  }

  void selectPickedTime({required int hour, required int minute}) {
    final now = ref.read(clockProvider)();
    final resolved = HangoutValidator.resolvePickedTime(
      now,
      hour: hour,
      minute: minute,
    );
    state = state.copyWith(
      startTime: resolved,
      clearQuickMinutes: true,
      clearServerError: true,
      errors: HangoutValidationErrors(
        title: state.errors.title,
        place: state.errors.place,
        maxPeople: state.errors.maxPeople,
        durationMinutes: state.errors.durationMinutes,
      ),
    );
  }

  void selectDurationMinutes(int minutes) {
    state = state.copyWith(
      durationMinutes: minutes,
      hasCustomEndTime: false,
      clearServerError: true,
      errors: HangoutValidationErrors(
        title: state.errors.title,
        place: state.errors.place,
        startTime: state.errors.startTime,
        maxPeople: state.errors.maxPeople,
      ),
    );
  }

  void selectPickedEndTime({required int hour, required int minute}) {
    final resolvedEnd = HangoutValidator.resolvePickedEndTime(
      startTime: state.startTime,
      hour: hour,
      minute: minute,
    );
    final duration = resolvedEnd.difference(state.startTime).inMinutes;
    state = state.copyWith(
      durationMinutes: duration,
      hasCustomEndTime: true,
      clearServerError: true,
      errors: HangoutValidationErrors(
        title: state.errors.title,
        place: state.errors.place,
        startTime: state.errors.startTime,
        maxPeople: state.errors.maxPeople,
        durationMinutes: HangoutValidator.validateDuration(duration),
      ),
    );
  }

  void incrementMaxPeople() {
    if (state.maxPeople >= HangoutValidator.maxPeopleLimit) return;
    _setMaxPeople(state.maxPeople + 1);
  }

  void decrementMaxPeople() {
    if (state.maxPeople <= HangoutValidator.minPeople) return;
    _setMaxPeople(state.maxPeople - 1);
  }

  void _setMaxPeople(int value) {
    state = state.copyWith(
      maxPeople: value,
      clearServerError: true,
      errors: HangoutValidationErrors(
        title: state.errors.title,
        place: state.errors.place,
        startTime: state.errors.startTime,
        durationMinutes: state.errors.durationMinutes,
      ),
    );
  }

  void clearTitleError() {
    if (state.errors.title == null && state.serverError == null) return;
    state = state.copyWith(
      clearServerError: true,
      errors: HangoutValidationErrors(
        place: state.errors.place,
        maxPeople: state.errors.maxPeople,
        startTime: state.errors.startTime,
        durationMinutes: state.errors.durationMinutes,
      ),
    );
  }

  void clearPlaceError() {
    if (state.errors.place == null && state.serverError == null) return;
    state = state.copyWith(
      clearServerError: true,
      errors: HangoutValidationErrors(
        title: state.errors.title,
        maxPeople: state.errors.maxPeople,
        startTime: state.errors.startTime,
        durationMinutes: state.errors.durationMinutes,
      ),
    );
  }

  Future<bool> submit({required String title, required String place}) async {
    if (state.isSubmitting) return false;

    final now = ref.read(clockProvider)();
    final errors = HangoutValidator.validate(
      title: title,
      place: place,
      maxPeople: state.maxPeople,
      startTime: state.startTime,
      now: now,
      durationMinutes: state.durationMinutes,
    );

    if (!errors.isValid) {
      state = state.copyWith(errors: errors, clearServerError: true);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      errors: const HangoutValidationErrors(),
      clearServerError: true,
    );

    try {
      await ref
          .read(hangoutRepositoryProvider)
          .create(
            NewHangout(
              title: title.trim(),
              place: place.trim(),
              startTime: state.startTime,
              maxPeople: state.maxPeople,
              durationMinutes: state.durationMinutes,
            ),
          );
      if (!ref.mounted) return true;
      state = state.copyWith(isSubmitting: false);
      await ref.read(hangoutsControllerProvider.notifier).silentRefresh();
      return true;
    } on HangoutException catch (e) {
      debugPrint('CREATE ERROR: ${e.runtimeType}: $e');
      if (!ref.mounted) return false;
      state = state.copyWith(isSubmitting: false, serverError: e.message);
      return false;
    } catch (e) {
      debugPrint('CREATE ERROR: ${e.runtimeType}: $e');
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSubmitting: false,
        serverError: const UnknownHangoutException().message,
      );
      return false;
    }
  }
}

final createHangoutControllerProvider =
    NotifierProvider<CreateHangoutController, CreateHangoutState>(
      CreateHangoutController.new,
      isAutoDispose: true,
    );
