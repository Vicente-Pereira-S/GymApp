import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/core/storage/app_storage_keys.dart';
import 'package:gym_app/core/storage/local_storage_service.dart';
import 'package:gym_app/data/seed/predefined_routines.dart';
import 'package:gym_app/domain/entities/routine.dart';
import 'package:gym_app/features/workout_state/providers/workout_state_provider.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory directory;
  late DateTime now;

  final Routine push = PredefinedRoutines.routines[0];
  final Routine pull = PredefinedRoutines.routines[1];

  WorkoutStateNotifier createNotifier() => WorkoutStateNotifier(now: () => now);

  // Closes and reopens the box, so data is really read back from disk.
  Future<WorkoutStateNotifier> restartApp() async {
    await Hive.close();
    await Hive.openBox<dynamic>(AppStorageKeys.appBox);
    return createNotifier();
  }

  Future<void> check(
    WorkoutStateNotifier notifier,
    Routine routine,
    int index,
  ) {
    return notifier.setExerciseCompleted(
      routineId: routine.id,
      exerciseId: routine.exercises[index].id,
      isCompleted: true,
    );
  }

  List<double> weights(WorkoutStateNotifier notifier, Routine routine, int i) {
    return notifier
        .getWeightHistoryForExercise(routine.exercises[i].id)
        .map((entry) => entry.weightKg)
        .toList();
  }

  setUp(() async {
    now = DateTime(2026, 6, 15, 18);
    directory = await Directory.systemTemp.createTemp('gym_app_test');
    Hive.init(directory.path);
    await Hive.openBox<dynamic>(AppStorageKeys.appBox);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  group('session checks', () {
    test('survive an app restart', () async {
      await check(createNotifier(), push, 0);
      now = now.add(const Duration(hours: 1));

      final notifier = await restartApp();

      expect(notifier.completedExercisesForRoutine(push), [push.exercises[0]]);
    });

    test('are discarded on load after the timeout', () async {
      await check(createNotifier(), push, 0);
      now = now.add(const Duration(hours: 13));

      final notifier = await restartApp();

      expect(notifier.completedExercisesForRoutine(push), isEmpty);
    });

    test('are discarded while the app stays open', () async {
      final notifier = createNotifier();
      await check(notifier, push, 0);

      now = now.add(const Duration(hours: 11));
      await notifier.discardStaleSession();
      expect(notifier.completedExercisesForRoutine(push), hasLength(1));

      now = now.add(const Duration(hours: 2));
      await notifier.discardStaleSession();
      expect(notifier.completedExercisesForRoutine(push), isEmpty);
    });
  });

  group('weight draft', () {
    test('can be cleared and stays cleared', () async {
      final exercise = push.exercises[0];
      final notifier = createNotifier();
      await notifier.updateExerciseDraft(exercise: exercise, weightKg: 100);
      await notifier.updateExerciseDraft(exercise: exercise, clearWeight: true);

      final restarted = await restartApp();

      expect(restarted.getDraftForExercise(exercise).weightKg, isNull);
    });

    test('is kept when only the note changes', () async {
      final exercise = push.exercises[0];
      final notifier = createNotifier();
      await notifier.updateExerciseDraft(exercise: exercise, weightKg: 80);
      await notifier.updateExerciseDraft(
        exercise: exercise,
        permanentNote: 'Slow',
      );

      expect(notifier.getDraftForExercise(exercise).weightKg, 80);
    });
  });

  group('finishRoutine', () {
    test('does nothing without checked exercises', () async {
      final notifier = createNotifier();

      expect(await notifier.finishRoutine(push), isFalse);
      expect(notifier.state.completedWorkoutDays, isEmpty);
    });

    test('only saves weights of checked exercises', () async {
      final notifier = createNotifier();
      for (final exercise in push.exercises) {
        await notifier.updateExerciseDraft(exercise: exercise, weightKg: 50);
      }
      await check(notifier, push, 0);

      expect(await notifier.finishRoutine(push), isTrue);

      final restarted = await restartApp();
      expect(weights(restarted, push, 0), [50]);
      expect(weights(restarted, push, 1), isEmpty);
      expect(restarted.completedExercisesForRoutine(push), isEmpty);
      expect(
        restarted.getRecommendedRoutine(PredefinedRoutines.routines),
        pull,
      );
    });

    test('records two routines on the same day', () async {
      final notifier = createNotifier();
      await check(notifier, push, 0);
      await notifier.finishRoutine(push);
      now = now.add(const Duration(hours: 1));
      await check(notifier, pull, 0);
      await notifier.finishRoutine(pull);

      expect(
        notifier.getCompletedWorkoutsForDate(now).map((e) => e.routineId),
        [push.id, pull.id],
      );
      expect(notifier.getCompletedCalendarDays(), {DateTime(2026, 6, 15)});
      expect(notifier.getLastCompletedRoutineName(), pull.name);
    });

    test('repeating a routine updates the same day', () async {
      final notifier = createNotifier();
      final exercise = push.exercises[0];

      for (final double weight in [50, 55]) {
        await notifier.updateExerciseDraft(
          exercise: exercise,
          weightKg: weight,
        );
        await check(notifier, push, 0);
        expect(await notifier.finishRoutine(push), isTrue);
      }

      expect(notifier.state.completedWorkoutDays, hasLength(1));
      expect(weights(notifier, push, 0), [55]);

      now = now.add(const Duration(days: 1));
      await check(notifier, push, 0);
      await notifier.finishRoutine(push);
      expect(weights(notifier, push, 0), [55, 55]);
    });
  });

  test('the cycle goes back to the first routine', () async {
    final notifier = createNotifier();
    final routines = PredefinedRoutines.routines;
    expect(notifier.getRecommendedRoutine(routines), routines.first);

    for (int i = 0; i < routines.length; i++) {
      await check(notifier, routines[i], 0);
      await notifier.finishRoutine(routines[i]);
      expect(
        notifier.getRecommendedRoutine(routines),
        routines[(i + 1) % routines.length],
      );
      now = now.add(const Duration(days: 1));
    }
  });

  test('reload picks up imported data and later edits keep it', () async {
    final exercise = push.exercises[0];
    final other = push.exercises[1];
    final notifier = createNotifier();
    await notifier.updateExerciseDraft(exercise: exercise, weightKg: 40);

    await LocalStorageService.write(AppStorageKeys.workoutState, {
      'exerciseDrafts': {
        exercise.id: {'sets': 3, 'repsMin': 8, 'repsMax': 10, 'weightKg': 90},
      },
    });
    notifier.reload();
    await notifier.updateExerciseDraft(exercise: other, weightKg: 20);

    final restarted = await restartApp();
    expect(restarted.getDraftForExercise(exercise).weightKg, 90);
    expect(restarted.getDraftForExercise(other).weightKg, 20);
  });
}
