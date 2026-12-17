import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/workouts.dart';
import '../theme.dart';
import 'draggable_card.dart';
import 'session_types.dart';
import 'workout_sheets.dart';

// One workout. Every change is saved right away.
class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen(this.id, {super.key});

  final String id;

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
  // The order right after a drag, until the database confirms it.
  List<WorkoutExercise>? _reordered;

  LocalDatabase get _db => ref.read(localDatabaseProvider);

  Future<void> _rename(Workout workout) async {
    final name = await askWorkoutName(
      context,
      workout.sessionType,
      current: workout.name,
    );
    if (name == null || !mounted) return;
    await renameWorkout(_db, workout.id, name);
  }

  Future<void> _delete(Workout workout) async {
    final db = _db;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await setWorkoutDeleted(db, workout.id, deleted: true);
    _offerUndo(
      messenger,
      'Treino excluído',
      () => setWorkoutDeleted(db, workout.id, deleted: false),
    );
  }

  Future<void> _add(SessionType type) async {
    final choice = await askExercise(context, type);
    if (!mounted) return;
    if (choice?.form case final form?) {
      await addExercise(_db, widget.id, form);
    }
  }

  Future<void> _edit(SessionType type, WorkoutExercise exercise) async {
    final choice = await askExercise(context, type, current: exercise);
    if (choice == null || !mounted) return;

    final db = _db;
    if (choice.form case final form?) {
      await changeExercise(db, exercise.id, form);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    await setExerciseDeleted(db, exercise.id, deleted: true);
    _offerUndo(
      messenger,
      type == SessionType.cardio ? 'Etapa excluída' : 'Exercício excluído',
      () => setExerciseDeleted(db, exercise.id, deleted: false),
    );
  }

  void _offerUndo(
    ScaffoldMessengerState messenger,
    String message,
    VoidCallback undo,
  ) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text(message),
          action: SnackBarAction(label: 'Desfazer', onPressed: undo),
        ),
      );
  }

  void _reorder(List<WorkoutExercise> exercises, int from, int to) {
    final moved = [...exercises];
    moved.insert(to, moved.removeAt(from));
    setState(() => _reordered = moved);
    reorderExercises(_db, [for (final exercise in moved) exercise.id]);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(workoutsProvider, (_, _) => _reordered = null);
    final trainings = ref.watch(workoutsProvider).value ?? [];
    final training = trainings
        .where((t) => t.workout.id == widget.id)
        .firstOrNull;
    // A new workout takes a moment to arrive, and a deleted one is closing.
    if (training == null) return const Scaffold();

    final (:workout, exercises: saved) = training;
    final type = workout.sessionType;
    final sameType = trainings.where((t) => t.workout.sessionType == type);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: Row(
          children: [
            if (type == SessionType.strength) ...[
              Text(
                workoutLetter(sameType.toList().indexOf(training)),
                style: numberStyle(44).copyWith(color: type.color),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Text(
                workout.name,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Renomear',
            onPressed: () => _rename(workout),
            icon: const Icon(Icons.edit),
          ),
          IconButton(
            tooltip: 'Excluir',
            onPressed: () => _delete(workout),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: _list(type, _reordered ?? saved),
    );
  }

  Widget _list(SessionType type, List<WorkoutExercise> exercises) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      buildDefaultDragHandles: false,
      proxyDecorator: draggedCard,
      onReorderItem: (from, to) => _reorder(exercises, from, to),
      itemCount: exercises.length,
      itemBuilder: (_, index) {
        final exercise = exercises[index];
        return DraggableCard(
          key: ValueKey(exercise.id),
          index: index,
          onTap: () => _edit(type, exercise),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  exercise.exerciseName,
                  style: const TextStyle(fontSize: 17),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatTarget(exercise),
                style: numberStyle(24).copyWith(color: type.color),
              ),
            ],
          ),
        );
      },
      footer: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: OutlinedButton.icon(
          style: outlinedIn(type.color),
          onPressed: () => _add(type),
          icon: const Icon(Icons.add),
          label: Text(
            type == SessionType.cardio
                ? 'Adicionar etapa'
                : 'Adicionar exercício',
          ),
        ),
      ),
    );
  }
}
