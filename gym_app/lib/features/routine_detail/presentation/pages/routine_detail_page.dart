import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_app/app/theme/app_colors.dart';
import 'package:gym_app/core/utils/weight_format.dart';
import 'package:gym_app/domain/entities/exercise.dart';
import 'package:gym_app/domain/entities/routine.dart';
import 'package:gym_app/features/exercise_detail/presentation/pages/exercise_detail_page.dart';
import 'package:gym_app/features/routine_detail/presentation/widgets/exercise_list_item.dart';
import 'package:gym_app/features/routine_detail/presentation/widgets/exercise_section.dart';
import 'package:gym_app/features/routine_detail/presentation/widgets/routine_timer_card.dart';
import 'package:gym_app/features/workout_state/providers/workout_state_provider.dart';
import 'package:gym_app/features/timer_state/providers/rest_timer_provider.dart';

class RoutineDetailPage extends ConsumerWidget {
  final Routine routine;

  const RoutineDetailPage({super.key, required this.routine});

  void _openExerciseDetail(BuildContext context, Exercise exercise) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ExerciseDetailPage(exercise: exercise)),
    );
  }

  String _workoutDataText(
    WorkoutStateNotifier workoutNotifier,
    Exercise exercise,
  ) {
    final draft = workoutNotifier.getDraftForExercise(exercise);

    final String setsAndReps =
        '${draft.sets} x ${draft.repsMin}-${draft.repsMax} reps';
    final double? weightKg = draft.weightKg;

    if (weightKg == null || weightKg <= 0) {
      return setsAndReps;
    }

    return '$setsAndReps · ${formatWeight(weightKg)} kg';
  }

  Future<void> _finishRoutine(BuildContext context, WidgetRef ref) async {
    final bool finished = await ref
        .read(workoutStateProvider.notifier)
        .finishRoutine(routine);

    if (finished && context.mounted) {
      await _handleRoutineCompleted(context, ref);
    }
  }

  Future<void> _confirmFinish(
    BuildContext context,
    WidgetRef ref,
    int pendingCount,
  ) async {
    final String pendingText = pendingCount == 1
        ? '1 exercise is still pending.'
        : '$pendingCount exercises are still pending.';

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Finish workout?'),
          content: Text('$pendingText Only completed exercises will be saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Finish'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      await _finishRoutine(context, ref);
    }
  }

  Future<void> _handleRoutineCompleted(
    BuildContext context,
    WidgetRef ref,
  ) async {
    ref.read(restTimerProvider.notifier).reset();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return const PopScope(canPop: false, child: _RoutineCompletedDialog());
      },
    );

    await Future.delayed(const Duration(milliseconds: 3000));

    if (!context.mounted) {
      return;
    }

    // Closes the dialog and goes back to home.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutStateProvider);

    final workoutNotifier = ref.read(workoutStateProvider.notifier);

    final pendingExercises = workoutNotifier.pendingExercisesForRoutine(
      routine,
    );

    final completedExercises = workoutNotifier.completedExercisesForRoutine(
      routine,
    );

    return Scaffold(
      appBar: AppBar(title: Text(routine.name)),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: RoutineTimerCard(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                children: [
                  ExerciseSection(
                    title: 'Pending',
                    child: pendingExercises.isEmpty
                        ? const _EmptyState(text: 'No pending exercises.')
                        : Column(
                            children: pendingExercises
                                .map(
                                  (exercise) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: ExerciseListItem(
                                      exercise: exercise,
                                      workoutDataText: _workoutDataText(
                                        workoutNotifier,
                                        exercise,
                                      ),
                                      isCompleted: false,
                                      onTap: () {
                                        _openExerciseDetail(context, exercise);
                                      },
                                      onChanged: (_) async {
                                        await workoutNotifier
                                            .setExerciseCompleted(
                                              routineId: routine.id,
                                              exerciseId: exercise.id,
                                              isCompleted: true,
                                            );

                                        if (context.mounted &&
                                            workoutNotifier
                                                .isRoutineFullyCompleted(
                                                  routine,
                                                )) {
                                          await _finishRoutine(context, ref);
                                        }
                                      },
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                  const SizedBox(height: 20),
                  ExerciseSection(
                    title: 'Completed',
                    child: completedExercises.isEmpty
                        ? const _EmptyState(
                            text: 'Completed exercises will appear here.',
                          )
                        : Column(
                            children: completedExercises
                                .map(
                                  (exercise) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: ExerciseListItem(
                                      exercise: exercise,
                                      workoutDataText: _workoutDataText(
                                        workoutNotifier,
                                        exercise,
                                      ),
                                      isCompleted: true,
                                      onTap: () {
                                        _openExerciseDetail(context, exercise);
                                      },
                                      onChanged: (_) {
                                        workoutNotifier.setExerciseCompleted(
                                          routineId: routine.id,
                                          exerciseId: exercise.id,
                                          isCompleted: false,
                                        );
                                      },
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                  if (completedExercises.isNotEmpty &&
                      pendingExercises.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => _confirmFinish(
                          context,
                          ref,
                          pendingExercises.length,
                        ),
                        child: const Text('Finish workout'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineCompletedDialog extends StatelessWidget {
  const _RoutineCompletedDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: AppColors.timerGreen,
              size: 64,
            ),
            SizedBox(height: 18),
            Text(
              'Routine completed',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Great work today.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String text;

  const _EmptyState({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
      ),
    );
  }
}
