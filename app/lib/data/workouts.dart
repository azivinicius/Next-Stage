import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_database.dart';

// A workout with its exercises, both in the order of the screen.
typedef Training = ({Workout workout, List<WorkoutExercise> exercises});

// What the person fills in for an exercise. With a single number of reps,
// repsMin and repsMax are the same.
typedef ExerciseForm = ({
  String name,
  int? sets,
  int? repsMin,
  int? repsMax,
  int? durationSec,
  int? distanceM,
});

final workoutsProvider = StreamProvider<List<Training>>((ref) {
  final db = ref.watch(localDatabaseProvider);
  final query =
      db.select(db.workouts).join([
          leftOuterJoin(
            db.workoutExercises,
            db.workoutExercises.workoutId.equalsExp(db.workouts.id) &
                db.workoutExercises.deletedAt.isNull(),
          ),
        ])
        ..where(db.workouts.deletedAt.isNull())
        ..orderBy([
          OrderingTerm.asc(db.workouts.position),
          OrderingTerm.asc(db.workoutExercises.position),
        ]);
  return query.watch().map((rows) {
    final trainings = <String, Training>{};
    for (final row in rows) {
      final workout = row.readTable(db.workouts);
      final training = trainings.putIfAbsent(
        workout.id,
        () => (workout: workout, exercises: []),
      );
      // A workout without exercises still comes as one row.
      final exercise = row.readTableOrNull(db.workoutExercises);
      if (exercise != null) training.exercises.add(exercise);
    }
    return trainings.values.toList();
  });
});

// Returns the id of the new workout.
Future<String> addWorkout(LocalDatabase db, SessionType type, String name) {
  return db.transaction(() async {
    final workout = await db
        .into(db.workouts)
        .insertReturning(
          WorkoutsCompanion.insert(
            sessionType: Value(type),
            name: name,
            position: await _nextPosition(db, 'workouts'),
          ),
        );
    return workout.id;
  });
}

Future<void> renameWorkout(LocalDatabase db, String id, String name) =>
    _updateWorkout(db, id, WorkoutsCompanion(name: Value(name)));

// Deleting only marks the row, so it can be undone.
Future<void> setWorkoutDeleted(
  LocalDatabase db,
  String id, {
  required bool deleted,
}) => _updateWorkout(
  db,
  id,
  WorkoutsCompanion(deletedAt: Value(deleted ? _now() : null)),
);

// The ids come in the new order.
Future<void> reorderWorkouts(LocalDatabase db, List<String> ids) {
  return db.transaction(() async {
    for (final (position, id) in ids.indexed) {
      await _updateWorkout(
        db,
        id,
        WorkoutsCompanion(position: Value(position)),
      );
    }
  });
}

Future<void> addExercise(
  LocalDatabase db,
  String workoutId,
  ExerciseForm form,
) {
  return db.transaction(() async {
    await db
        .into(db.workoutExercises)
        .insert(
          WorkoutExercisesCompanion.insert(
            workoutId: workoutId,
            exerciseName: form.name,
            position: await _nextPosition(db, 'workout_exercises'),
            sets: Value(form.sets),
            repsMin: Value(form.repsMin),
            repsMax: Value(form.repsMax),
            durationSec: Value(form.durationSec),
            distanceM: Value(form.distanceM),
          ),
        );
  });
}

Future<void> changeExercise(LocalDatabase db, String id, ExerciseForm form) =>
    _updateExercise(
      db,
      id,
      WorkoutExercisesCompanion(
        exerciseName: Value(form.name),
        sets: Value(form.sets),
        repsMin: Value(form.repsMin),
        repsMax: Value(form.repsMax),
        durationSec: Value(form.durationSec),
        distanceM: Value(form.distanceM),
      ),
    );

Future<void> setExerciseDeleted(
  LocalDatabase db,
  String id, {
  required bool deleted,
}) => _updateExercise(
  db,
  id,
  WorkoutExercisesCompanion(deletedAt: Value(deleted ? _now() : null)),
);

Future<void> reorderExercises(LocalDatabase db, List<String> ids) {
  return db.transaction(() async {
    for (final (position, id) in ids.indexed) {
      await _updateExercise(
        db,
        id,
        WorkoutExercisesCompanion(position: Value(position)),
      );
    }
  });
}

// Does nothing when there are workouts of this type, so a double tap adds them
// only once.
Future<void> addStarterWorkouts(LocalDatabase db, SessionType type) {
  return db.transaction(() async {
    final existing =
        await (db.select(db.workouts)..where(
              (t) => t.sessionType.equalsValue(type) & t.deletedAt.isNull(),
            ))
            .get();
    if (existing.isNotEmpty) return;

    for (final (name, exercises) in _starterWorkouts[type]!) {
      final id = await addWorkout(db, type, name);
      for (final exercise in exercises) {
        await addExercise(db, id, exercise);
      }
    }
  });
}

// A to Z by the order on the screen, then numbers.
String workoutLetter(int index) =>
    index < 26 ? String.fromCharCode(65 + index) : '${index + 1}';

// The target the way it is written on paper, such as 4 × 4–6 or 8 × 30 s.
String formatTarget(WorkoutExercise exercise) {
  final WorkoutExercise(:sets, :repsMin, :repsMax, :durationSec, :distanceM) =
      exercise;
  final amount = durationSec != null
      ? formatDuration(durationSec)
      : distanceM != null
      ? formatDistance(distanceM)
      : repsMin == repsMax
      ? repsMin
      : '$repsMin–$repsMax';
  if (amount == null) {
    return sets == null ? '' : count(sets, 'série', 'séries');
  }
  if (sets != null) return '$sets × $amount';
  return repsMin == null ? '$amount' : '$amount reps';
}

String formatDuration(int seconds) =>
    seconds % 60 == 0 ? '${seconds ~/ 60} min' : '$seconds s';

String formatDistance(int metres) {
  if (metres < 1000) return '$metres m';
  final km = metres / 1000;
  final text = metres % 1000 == 0 ? '${metres ~/ 1000}' : '$km';
  return '${text.replaceFirst('.', ',')} km';
}

String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';

// The line under the name in the list: how long a cardio is, or how many sets
// the others have.
String workoutSummary(Training training) {
  final (:workout, :exercises) = training;
  final isCardio = workout.sessionType == SessionType.cardio;
  var sets = 0, seconds = 0, metres = 0;
  for (final exercise in exercises) {
    sets += exercise.sets ?? 0;
    seconds += (exercise.sets ?? 1) * (exercise.durationSec ?? 0);
    metres += (exercise.sets ?? 1) * (exercise.distanceM ?? 0);
  }
  return [
    isCardio
        ? count(exercises.length, 'etapa', 'etapas')
        : count(exercises.length, 'exercício', 'exercícios'),
    if (!isCardio && sets > 0) count(sets, 'série', 'séries'),
    if (isCardio && seconds > 0)
      seconds < 60 ? '$seconds s' : '${(seconds / 60).round()} min',
    if (isCardio && metres > 0) formatDistance(metres),
  ].join(' · ');
}

DateTime _now() => DateTime.now().toUtc();

Future<int> _nextPosition(LocalDatabase db, String table) async {
  final row = await db
      .customSelect(
        'SELECT coalesce(max(position), -1) + 1 AS next FROM $table',
      )
      .getSingle();
  return row.read<int>('next');
}

Future<void> _updateWorkout(
  LocalDatabase db,
  String id,
  WorkoutsCompanion changes,
) => (db.update(db.workouts)..where((t) => t.id.equals(id))).write(
  changes.copyWith(updatedAt: Value(_now())),
);

Future<void> _updateExercise(
  LocalDatabase db,
  String id,
  WorkoutExercisesCompanion changes,
) => (db.update(db.workoutExercises)..where((t) => t.id.equals(id))).write(
  changes.copyWith(updatedAt: Value(_now())),
);

ExerciseForm _reps(String name, int sets, int repsMin, int repsMax) => (
  name: name,
  sets: sets,
  repsMin: repsMin,
  repsMax: repsMax,
  durationSec: null,
  distanceM: null,
);

ExerciseForm _time(String name, int? sets, int seconds) => (
  name: name,
  sets: sets,
  repsMin: null,
  repsMax: null,
  durationSec: seconds,
  distanceM: null,
);

final _starterWorkouts = <SessionType, List<(String, List<ExerciseForm>)>>{
  SessionType.strength: [
    (
      'Peito, ombro e tríceps',
      [
        _reps('Supino reto com barra', 4, 4, 6),
        _reps('Supino inclinado com halteres', 3, 8, 10),
        _reps('Desenvolvimento sentado com halteres', 3, 8, 10),
        _reps('Elevação lateral', 3, 12, 15),
        _reps('Tríceps testa', 3, 8, 12),
        _reps('Tríceps na polia', 3, 10, 12),
      ],
    ),
    (
      'Costas e bíceps',
      [
        _reps('Remada curvada com barra', 4, 6, 8),
        _reps('Puxada alta na polia', 3, 8, 10),
        _reps('Remada baixa na polia', 3, 8, 10),
        _reps('Crucifixo inverso', 3, 12, 15),
        _reps('Rosca direta com barra', 3, 8, 12),
        _reps('Rosca martelo', 3, 10, 12),
      ],
    ),
    (
      'Pernas',
      [
        _reps('Agachamento livre', 4, 4, 6),
        _reps('Leg press', 3, 8, 10),
        _reps('Cadeira extensora', 3, 10, 12),
        _reps('Mesa flexora', 3, 8, 12),
        _reps('Panturrilha em pé', 4, 10, 15),
      ],
    ),
    (
      'Peito, ombro e tríceps',
      [
        _reps('Supino inclinado com barra', 4, 6, 8),
        _reps('Desenvolvimento sentado com barra', 3, 6, 8),
        _reps('Supino reto com halteres', 3, 8, 10),
        _reps('Elevação lateral', 3, 12, 15),
        _reps('Supino fechado', 3, 6, 8),
        _reps('Tríceps francês', 3, 10, 12),
      ],
    ),
    (
      'Costas e bíceps',
      [
        _reps('Puxada fechada na polia', 4, 6, 8),
        _reps('Remada unilateral com halter', 3, 8, 10),
        _reps('Remada com apoio no peito', 3, 8, 10),
        _reps('Encolhimento', 3, 10, 12),
        _reps('Rosca alternada', 3, 8, 12),
        _reps('Rosca Scott', 3, 8, 12),
      ],
    ),
    (
      'Pernas e terra',
      [
        _reps('Mesa flexora leve (ativação)', 2, 12, 15),
        _reps('Levantamento terra', 3, 3, 5),
        _reps('Leg press', 3, 8, 10),
        _reps('Elevação pélvica', 3, 8, 12),
        _reps('Panturrilha sentado', 4, 12, 15),
      ],
    ),
  ],
  SessionType.cardio: [
    (
      'HIIT',
      [
        _time('Aquecimento', null, 600),
        _time('Correr forte', 8, 30),
        _time('Andar entre os tiros', 8, 90),
        _time('Voltar à calma', null, 300),
      ],
    ),
    (
      'Sprint',
      [
        _time('Aquecimento', null, 600),
        _time('Tiro', 6, 15),
        _time('Andar entre os tiros', 6, 120),
        _time('Voltar à calma', null, 300),
      ],
    ),
    (
      'Corrida leve',
      [
        _time('Andar', null, 300),
        _time('Correr leve', null, 1800),
        _time('Andar', null, 300),
      ],
    ),
  ],
  SessionType.core: [
    (
      'Abdominal',
      [
        _time('Prancha', 3, 30),
        _reps('Abdominal no chão', 3, 12, 15),
        _reps('Elevação de pernas deitado', 3, 10, 12),
        _time('Prancha lateral (cada lado)', 3, 20),
      ],
    ),
    (
      'Alongamento',
      [
        _time('Posterior de coxa', 2, 30),
        _time('Quadríceps', 2, 30),
        _time('Flexor do quadril', 2, 30),
        _time('Panturrilha', 2, 30),
        _time('Peitoral', 2, 30),
        _time('Costas', 2, 30),
      ],
    ),
  ],
};
