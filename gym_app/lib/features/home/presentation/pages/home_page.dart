import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_app/app/theme/app_colors.dart';
import 'package:gym_app/data/seed/predefined_routines.dart';
import 'package:gym_app/domain/entities/routine.dart';
import 'package:gym_app/features/home/presentation/widgets/recommended_routine_banner.dart';
import 'package:gym_app/features/home/presentation/widgets/routine_card.dart';
import 'package:gym_app/features/home/presentation/widgets/two_week_calendar.dart';
import 'package:gym_app/features/home/utils/two_week_dates.dart';
import 'package:gym_app/features/routine_detail/presentation/pages/routine_detail_page.dart';
import 'package:gym_app/features/workout_state/providers/workout_state_provider.dart';
import 'package:gym_app/features/data_management/presentation/pages/data_management_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(workoutStateProvider);
    final workoutNotifier = ref.read(workoutStateProvider.notifier);

    final List<Routine> routines = PredefinedRoutines.routines;
    final Routine recommendedRoutine = workoutNotifier.getRecommendedRoutine(
      routines,
    );

    final Set<DateTime> completedDays = workoutNotifier
        .getCompletedCalendarDays();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gym App'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'data_management') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DataManagementPage()),
                );
              }
            },
            itemBuilder: (context) {
              return const [
                PopupMenuItem(
                  value: 'data_management',
                  child: Text('Export / Import Data'),
                ),
              ];
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TwoWeekCalendar(
              visibleDates: buildTwoWeekDates(DateTime.now()),
              completedDays: completedDays,
            ),
            const SizedBox(height: 16),
            RecommendedRoutineBanner(
              recommendedRoutineName: recommendedRoutine.name,
              lastRoutineName: workoutNotifier.getLastCompletedRoutineName(),
            ),
            const SizedBox(height: 20),
            const Text(
              'Your routines',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ...routines.map(
              (routine) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: RoutineCard(
                  routineName: routine.name,
                  isRecommended: routine.id == recommendedRoutine.id,
                  onTap: () {
                    workoutNotifier.discardStaleSession();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RoutineDetailPage(routine: routine),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
