import 'package:gym_app/domain/entities/completed_workout_day.dart';
import 'package:gym_app/domain/entities/exercise_draft_data.dart';
import 'package:gym_app/domain/entities/exercise_weight_entry.dart';

class WorkoutState {
  final Map<String, Set<String>> completedExerciseIdsByRoutine;

  /// Last time an exercise was checked or unchecked.
  final DateTime? sessionUpdatedAt;
  final Map<String, ExerciseDraftData> exerciseDrafts;
  final List<CompletedWorkoutDay> completedWorkoutDays;
  final Map<String, List<ExerciseWeightEntry>> weightHistoryByExercise;

  const WorkoutState({
    required this.completedExerciseIdsByRoutine,
    required this.exerciseDrafts,
    required this.completedWorkoutDays,
    required this.weightHistoryByExercise,
    this.sessionUpdatedAt,
  });

  factory WorkoutState.initial() {
    return const WorkoutState(
      completedExerciseIdsByRoutine: {},
      exerciseDrafts: {},
      completedWorkoutDays: [],
      weightHistoryByExercise: {},
    );
  }

  WorkoutState copyWith({
    Map<String, Set<String>>? completedExerciseIdsByRoutine,
    Map<String, ExerciseDraftData>? exerciseDrafts,
    List<CompletedWorkoutDay>? completedWorkoutDays,
    Map<String, List<ExerciseWeightEntry>>? weightHistoryByExercise,
    DateTime? sessionUpdatedAt,
  }) {
    return WorkoutState(
      completedExerciseIdsByRoutine:
          completedExerciseIdsByRoutine ?? this.completedExerciseIdsByRoutine,
      exerciseDrafts: exerciseDrafts ?? this.exerciseDrafts,
      completedWorkoutDays: completedWorkoutDays ?? this.completedWorkoutDays,
      weightHistoryByExercise:
          weightHistoryByExercise ?? this.weightHistoryByExercise,
      sessionUpdatedAt: sessionUpdatedAt ?? this.sessionUpdatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'completedExerciseIdsByRoutine': completedExerciseIdsByRoutine.map(
        (routineId, exerciseIds) => MapEntry(routineId, exerciseIds.toList()),
      ),
      'sessionUpdatedAt': sessionUpdatedAt?.toIso8601String(),
      'exerciseDrafts': exerciseDrafts.map(
        (exerciseId, draft) => MapEntry(exerciseId, draft.toMap()),
      ),
      'completedWorkoutDays': completedWorkoutDays
          .map((entry) => entry.toMap())
          .toList(),
      'weightHistoryByExercise': weightHistoryByExercise.map(
        (exerciseId, entries) => MapEntry(
          exerciseId,
          entries.map((entry) => entry.toMap()).toList(),
        ),
      ),
    };
  }

  factory WorkoutState.fromMap(Map<dynamic, dynamic> map) {
    final rawCompletedIds =
        (map['completedExerciseIdsByRoutine'] as Map<dynamic, dynamic>?) ?? {};
    final rawSessionUpdatedAt = map['sessionUpdatedAt'] as String?;
    final rawDrafts = (map['exerciseDrafts'] as Map<dynamic, dynamic>?) ?? {};
    final rawHistory = (map['completedWorkoutDays'] as List<dynamic>?) ?? [];
    final rawWeightHistory =
        (map['weightHistoryByExercise'] as Map<dynamic, dynamic>?) ?? {};

    return WorkoutState(
      completedExerciseIdsByRoutine: rawCompletedIds.map(
        (key, value) => MapEntry(
          key.toString(),
          (value as List<dynamic>).map((id) => id.toString()).toSet(),
        ),
      ),
      sessionUpdatedAt: rawSessionUpdatedAt == null
          ? null
          : DateTime.parse(rawSessionUpdatedAt),
      exerciseDrafts: rawDrafts.map(
        (key, value) => MapEntry(
          key.toString(),
          ExerciseDraftData.fromMap(value as Map<dynamic, dynamic>),
        ),
      ),
      completedWorkoutDays: rawHistory
          .map(
            (item) =>
                CompletedWorkoutDay.fromMap(item as Map<dynamic, dynamic>),
          )
          .toList(),
      weightHistoryByExercise: rawWeightHistory.map(
        (key, value) => MapEntry(
          key.toString(),
          (value as List<dynamic>)
              .map(
                (item) =>
                    ExerciseWeightEntry.fromMap(item as Map<dynamic, dynamic>),
              )
              .toList(),
        ),
      ),
    );
  }
}
