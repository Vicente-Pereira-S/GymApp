import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_app/core/storage/app_storage_keys.dart';
import 'package:gym_app/core/storage/local_storage_service.dart';
import 'package:gym_app/domain/entities/completed_workout_day.dart';
import 'package:gym_app/domain/entities/exercise.dart';
import 'package:gym_app/domain/entities/exercise_draft_data.dart';
import 'package:gym_app/domain/entities/exercise_weight_entry.dart';
import 'package:gym_app/domain/entities/routine.dart';
import 'package:gym_app/features/workout_state/state/workout_state.dart';

final workoutStateProvider =
    StateNotifierProvider<WorkoutStateNotifier, WorkoutState>(
      (ref) => WorkoutStateNotifier(),
    );

class WorkoutStateNotifier extends StateNotifier<WorkoutState> {
  /// Checks left untouched for longer than this belong to an old workout.
  static const Duration sessionTimeout = Duration(hours: 12);

  final DateTime Function() _now;

  WorkoutStateNotifier({DateTime Function() now = DateTime.now})
    : _now = now,
      super(_loadInitialState(now()));

  static WorkoutState _loadInitialState(DateTime now) {
    final dynamic rawData = LocalStorageService.read(
      AppStorageKeys.workoutState,
    );

    if (rawData is Map) {
      return _withoutStaleSession(WorkoutState.fromMap(rawData), now);
    }

    return WorkoutState.initial();
  }

  static WorkoutState _withoutStaleSession(WorkoutState state, DateTime now) {
    final DateTime? updatedAt = state.sessionUpdatedAt;

    if (state.completedExerciseIdsByRoutine.isEmpty ||
        (updatedAt != null && now.difference(updatedAt) <= sessionTimeout)) {
      return state;
    }

    return state.copyWith(completedExerciseIdsByRoutine: {});
  }

  /// Replaces the in-memory state with what is stored, e.g. after an import.
  void reload() {
    state = _loadInitialState(_now());
  }

  Future<void> discardStaleSession() async {
    final WorkoutState updated = _withoutStaleSession(state, _now());

    if (identical(updated, state)) {
      return;
    }

    state = updated;
    await _persistState();
  }

  Future<void> _persistState() async {
    await LocalStorageService.write(AppStorageKeys.workoutState, state.toMap());
  }

  ExerciseDraftData getDraftForExercise(Exercise exercise) {
    return state.exerciseDrafts[exercise.id] ??
        ExerciseDraftData(
          sets: exercise.defaultSets,
          repsMin: exercise.defaultRepsMin,
          repsMax: exercise.defaultRepsMax,
          weightKg: null,
          permanentNote: exercise.permanentNote,
        );
  }

  List<ExerciseWeightEntry> getWeightHistoryForExercise(String exerciseId) {
    final entries =
        state.weightHistoryByExercise[exerciseId] ??
        const <ExerciseWeightEntry>[];
    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    return sorted;
  }

  bool isExerciseCompleted({
    required String routineId,
    required String exerciseId,
  }) {
    final Set<String> completedIds =
        state.completedExerciseIdsByRoutine[routineId] ?? <String>{};

    return completedIds.contains(exerciseId);
  }

  List<Exercise> pendingExercisesForRoutine(Routine routine) {
    final Set<String> completedIds =
        state.completedExerciseIdsByRoutine[routine.id] ?? <String>{};

    return routine.exercises
        .where((exercise) => !completedIds.contains(exercise.id))
        .toList();
  }

  List<Exercise> completedExercisesForRoutine(Routine routine) {
    final Set<String> completedIds =
        state.completedExerciseIdsByRoutine[routine.id] ?? <String>{};

    return routine.exercises
        .where((exercise) => completedIds.contains(exercise.id))
        .toList();
  }

  Future<void> setExerciseCompleted({
    required String routineId,
    required String exerciseId,
    required bool isCompleted,
  }) async {
    final Map<String, Set<String>> updatedMap = {
      ...state.completedExerciseIdsByRoutine,
    };

    final Set<String> currentSet = {...(updatedMap[routineId] ?? <String>{})};

    if (isCompleted) {
      currentSet.add(exerciseId);
    } else {
      currentSet.remove(exerciseId);
    }

    updatedMap[routineId] = currentSet;

    state = state.copyWith(
      completedExerciseIdsByRoutine: updatedMap,
      sessionUpdatedAt: _now(),
    );

    await _persistState();
  }

  Future<void> updateExerciseDraft({
    required Exercise exercise,
    int? sets,
    int? repsMin,
    int? repsMax,
    double? weightKg,
    String? permanentNote,
    bool clearWeight = false,
  }) async {
    final ExerciseDraftData current = getDraftForExercise(exercise);

    final Map<String, ExerciseDraftData> updatedDrafts = {
      ...state.exerciseDrafts,
      exercise.id: current.copyWith(
        sets: sets,
        repsMin: repsMin,
        repsMax: repsMax,
        weightKg: weightKg,
        permanentNote: permanentNote,
        clearWeight: clearWeight,
      ),
    };

    state = state.copyWith(exerciseDrafts: updatedDrafts);

    await _persistState();
  }

  bool isRoutineFullyCompleted(Routine routine) {
    final Set<String> completedIds =
        state.completedExerciseIdsByRoutine[routine.id] ?? <String>{};

    return routine.exercises.isNotEmpty &&
        routine.exercises.every(
          (exercise) => completedIds.contains(exercise.id),
        );
  }

  List<CompletedWorkoutDay> getCompletedWorkoutsForDate(DateTime date) {
    return state.completedWorkoutDays
        .where((entry) => _isSameDay(entry.date, date))
        .toList();
  }

  /// Records today's workout using only the checked exercises.
  ///
  /// Returns false when nothing is checked. Finishing the same routine twice on
  /// one day updates that day's weights instead of adding a second workout.
  Future<bool> finishRoutine(Routine routine) async {
    final List<Exercise> completedExercises = completedExercisesForRoutine(
      routine,
    );

    if (completedExercises.isEmpty) {
      return false;
    }

    final DateTime now = _now();
    final bool alreadyRecordedToday = getCompletedWorkoutsForDate(
      now,
    ).any((entry) => entry.routineId == routine.id);

    final Map<String, List<ExerciseWeightEntry>> updatedWeightHistory = {
      ...state.weightHistoryByExercise,
    };

    for (final exercise in completedExercises) {
      final double? weight = getDraftForExercise(exercise).weightKg;

      if (weight == null || weight <= 0) {
        continue;
      }

      updatedWeightHistory[exercise.id] = [
        ...(updatedWeightHistory[exercise.id] ?? <ExerciseWeightEntry>[]).where(
          (entry) => !_isSameDay(entry.date, now),
        ),
        ExerciseWeightEntry(
          date: now,
          exerciseId: exercise.id,
          weightKg: weight,
        ),
      ];
    }

    final Map<String, Set<String>> updatedChecks = {
      ...state.completedExerciseIdsByRoutine,
    }..remove(routine.id);

    state = state.copyWith(
      completedWorkoutDays: [
        ...state.completedWorkoutDays,
        if (!alreadyRecordedToday)
          CompletedWorkoutDay(
            date: now,
            routineId: routine.id,
            routineName: routine.name,
          ),
      ],
      completedExerciseIdsByRoutine: updatedChecks,
      weightHistoryByExercise: updatedWeightHistory,
    );

    await _persistState();
    return true;
  }

  Routine getRecommendedRoutine(List<Routine> routines) {
    if (routines.isEmpty) {
      throw Exception('No routines available.');
    }

    if (state.completedWorkoutDays.isEmpty) {
      return routines.first;
    }

    final List<CompletedWorkoutDay> sortedHistory = [
      ...state.completedWorkoutDays,
    ]..sort((a, b) => a.date.compareTo(b.date));

    final CompletedWorkoutDay lastCompleted = sortedHistory.last;

    final Routine? lastRoutine = routines
        .where((routine) => routine.id == lastCompleted.routineId)
        .cast<Routine?>()
        .firstOrNull;

    if (lastRoutine == null) {
      return routines.first;
    }

    final int nextOrder = (lastRoutine.cycleOrder + 1) % routines.length;

    return routines.firstWhere(
      (routine) => routine.cycleOrder == nextOrder,
      orElse: () => routines.first,
    );
  }

  String getLastCompletedRoutineName() {
    if (state.completedWorkoutDays.isEmpty) {
      return 'None yet';
    }

    final List<CompletedWorkoutDay> sortedHistory = [
      ...state.completedWorkoutDays,
    ]..sort((a, b) => a.date.compareTo(b.date));

    return sortedHistory.last.routineName;
  }

  Set<DateTime> getCompletedCalendarDays() {
    return state.completedWorkoutDays
        .map(
          (entry) =>
              DateTime(entry.date.year, entry.date.month, entry.date.day),
        )
        .toSet();
  }

  void resetRoutineSession(String routineId) {
    final Map<String, Set<String>> updatedMap = {
      ...state.completedExerciseIdsByRoutine,
    };

    updatedMap.remove(routineId);

    state = state.copyWith(completedExerciseIdsByRoutine: updatedMap);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull {
    if (isEmpty) {
      return null;
    }

    return first;
  }
}
