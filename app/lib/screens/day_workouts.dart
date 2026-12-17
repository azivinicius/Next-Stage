import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/week.dart';
import '../data/workouts.dart';
import '../theme.dart';
import 'session_types.dart';
import 'workout_screen.dart';

// The trainings of one day, with a box to mark each one as done.
class DayWorkouts extends ConsumerWidget {
  const DayWorkouts({super.key, required this.day, required this.isToday});

  // Written as YYYY-MM-DD.
  final String day;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainings = ref.watch(dayWorkoutsProvider(day)).value;
    if (trainings == null || trainings.isEmpty && !isToday) {
      return const SizedBox.shrink();
    }
    final hasWeek = ref.watch(weekProvider).value?.isNotEmpty ?? false;
    final summaries = {
      for (final training in ref.watch(workoutsProvider).value ?? <Training>[])
        training.workout.id: workoutSummary(training),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isToday ? 'Treinos de hoje' : 'Treinos do dia',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              if (trainings.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    hasWeek
                        ? 'Dia de descanso.'
                        : 'Monte sua semana na aba Semana.',
                    style: const TextStyle(
                      fontSize: 16,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              for (final training in trainings)
                _row(context, ref, training, summaries[training.workout.id]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    DayWorkout training,
    String? summary,
  ) {
    final (plannedId: _, :workout, :minute, :done) = training;
    final color = workout.sessionType.color;
    return Row(
      children: [
        Semantics(
          checked: done,
          label: workout.name,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setWorkoutDone(
              ref.read(localDatabaseProvider),
              training,
              day,
              done: !done,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 14, 14, 14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: done ? color : Colors.transparent,
                  border: Border.all(color: color, width: 2.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: done
                    ? const Icon(
                        Icons.check,
                        size: 24,
                        color: AppColors.background,
                      )
                    : null,
              ),
            ),
          ),
        ),
        Expanded(
          child: InkWell(
            // A training deleted in Treinos has no screen to open.
            onTap: summary == null
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => WorkoutScreen(workout.id),
                    ),
                  ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        workout.name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: done ? AppColors.muted : AppColors.white,
                        ),
                      ),
                      Text(
                        summary ?? workout.sessionType.label,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  formatMinute(minute),
                  style: numberStyle(24)
                      .copyWith(color: done ? AppColors.muted : color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
