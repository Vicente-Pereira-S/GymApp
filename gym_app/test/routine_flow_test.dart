import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app/app.dart';
import 'package:gym_app/core/storage/app_storage_keys.dart';
import 'package:gym_app/data/seed/predefined_routines.dart';
import 'package:gym_app/features/home/presentation/pages/home_page.dart';
import 'package:gym_app/features/timer_state/providers/rest_timer_provider.dart';
import 'package:gym_app/features/workout_state/providers/workout_state_provider.dart';
import 'package:hive/hive.dart';

// Avoids the notifications plugin, which is not available in tests.
class _FakeRestTimerNotifier extends RestTimerNotifier {
  @override
  Future<void> reset() async {}
}

void main() {
  final push = PredefinedRoutines.routines.first;

  // An in-memory box, because widget tests cannot wait for real disk access.
  setUp(() async {
    await Hive.openBox<dynamic>(AppStorageKeys.appBox, bytes: Uint8List(0));
  });

  tearDown(() => Hive.close());

  Future<WorkoutStateNotifier> openPush(
    WidgetTester tester, {
    required int checkedCount,
  }) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          restTimerProvider.overrideWith((ref) => _FakeRestTimerNotifier()),
        ],
        child: const GymApp(),
      ),
    );

    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(HomePage)),
    ).read(workoutStateProvider.notifier);

    await notifier.updateExerciseDraft(
      exercise: push.exercises.first,
      weightKg: 80,
    );
    for (final exercise in push.exercises.take(checkedCount)) {
      await notifier.setExerciseCompleted(
        routineId: push.id,
        exerciseId: exercise.id,
        isCompleted: true,
      );
    }

    await tester.pumpAndSettle();
    await tester.tap(find.text(push.name).last);
    await tester.pumpAndSettle();
    return notifier;
  }

  testWidgets('the list shows the weight when there is one', (tester) async {
    await openPush(tester, checkedCount: 0);

    expect(find.text('3 x 8-10 reps · 80 kg'), findsOneWidget);
    expect(find.text('3 x 8-10 reps'), findsOneWidget);
    expect(find.text('Finish workout'), findsNothing);
  });

  testWidgets('pressing back on the completed popup ends at home', (
    tester,
  ) async {
    final notifier = await openPush(
      tester,
      checkedCount: push.exercises.length - 1,
    );

    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Routine completed'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Routine completed'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('Routine completed'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(notifier.state.completedWorkoutDays, hasLength(1));
  });

  testWidgets('a workout can be finished with pending exercises', (
    tester,
  ) async {
    final notifier = await openPush(tester, checkedCount: 1);

    await tester.tap(find.text('Finish workout'));
    await tester.pumpAndSettle();
    expect(find.textContaining('6 exercises are still pending'), findsOne);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(notifier.state.completedWorkoutDays, isEmpty);

    await tester.tap(find.text('Finish workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(notifier.state.completedWorkoutDays, hasLength(1));
    expect(notifier.state.weightHistoryByExercise.keys, [
      push.exercises.first.id,
    ]);
  });
}
