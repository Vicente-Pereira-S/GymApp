import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/utils/weight_format.dart';
import 'package:gym_app/data/seed/predefined_routines.dart';
import 'package:gym_app/features/home/utils/two_week_dates.dart';
import 'package:gym_app/features/workout_state/state/workout_state.dart';

void main() {
  // Format written by v2.0.1 and earlier.
  final Map<String, dynamic> oldData = {
    'exerciseDrafts': {
      'push_1_ex_1': {
        'sets': 3,
        'repsMin': 8,
        'repsMax': 10,
        'weightKg': 62.5,
        'permanentNote': 'Bench at 30',
      },
    },
    'completedWorkoutDays': [
      {
        'date': '2026-06-15T00:00:00.000',
        'routineId': 'push_1',
        'routineName': 'Push 1',
      },
    ],
    'weightHistoryByExercise': {
      'push_1_ex_1': [
        {
          'date': '2026-06-15T00:00:00.000',
          'exerciseId': 'push_1_ex_1',
          'weightKg': 62.5,
        },
      ],
    },
  };

  test('reads data saved by previous versions', () {
    final state = WorkoutState.fromMap(oldData);

    expect(state.exerciseDrafts['push_1_ex_1']!.weightKg, 62.5);
    expect(state.exerciseDrafts['push_1_ex_1']!.permanentNote, 'Bench at 30');
    expect(state.completedWorkoutDays.single.routineId, 'push_1');
    expect(state.weightHistoryByExercise['push_1_ex_1'], hasLength(1));
    expect(state.completedExerciseIdsByRoutine, isEmpty);
    expect(state.sessionUpdatedAt, isNull);
  });

  test('survives a JSON backup round trip', () {
    final original = WorkoutState.fromMap(oldData).copyWith(
      completedExerciseIdsByRoutine: {
        'push_1': {'push_1_ex_1', 'push_1_ex_2'},
      },
      sessionUpdatedAt: DateTime(2026, 6, 15, 18, 30),
    );

    final decoded = jsonDecode(jsonEncode(original.toMap()));
    final restored = WorkoutState.fromMap(decoded as Map<String, dynamic>);

    expect(restored.toMap(), original.toMap());
    expect(
      restored.completedExerciseIdsByRoutine,
      original.completedExerciseIdsByRoutine,
    );
  });

  test('exercise ids are unique and retired ids are not reused', () {
    final ids = PredefinedRoutines.routines
        .expand((routine) => routine.exercises)
        .map((exercise) => exercise.id)
        .toList();

    expect(ids.toSet(), hasLength(ids.length));
    expect(ids, isNot(contains('legs_1_ex_2')));
    expect(ids, isNot(contains('pull_2_ex_2')));
  });

  test('weights are shown without a useless decimal', () {
    expect(formatWeight(80), '80');
    expect(formatWeight(22.5), '22.5');
  });

  // Only meaningful with TZ=America/Santiago (or another zone with DST).
  for (final today in [
    DateTime(2026, 4, 8),
    DateTime(2026, 9, 9),
    DateTime(2026, 12, 31),
  ]) {
    test('calendar shows 14 consecutive days around $today', () {
      final dates = buildTwoWeekDates(today);

      expect(dates, hasLength(14));
      expect(dates.first.weekday, DateTime.monday);
      expect(dates.skip(7), contains(today));
      for (int i = 1; i < dates.length; i++) {
        final previous = dates[i - 1];
        final expected = DateTime(
          previous.year,
          previous.month,
          previous.day + 1,
        );
        expect(dates[i], expected);
      }
    });
  }
}
