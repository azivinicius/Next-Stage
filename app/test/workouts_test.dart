import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/backup.dart';
import 'package:next_stage/data/local_database.dart';
import 'package:next_stage/data/workouts.dart';

void main() {
  late LocalDatabase db;

  LocalDatabase openDatabase([String? setup]) => LocalDatabase(
    DatabaseConnection(
      NativeDatabase.memory(
        setup: setup == null ? null : (raw) => raw.execute(setup),
      ),
      closeStreamsSynchronously: true,
    ),
  );

  setUp(() => db = openDatabase());
  tearDown(() => db.close());

  // What the screen would show if it opened now.
  Future<List<Training>> trainings() async {
    final container = ProviderContainer(
      overrides: [localDatabaseProvider.overrideWithValue(db)],
    );
    container.listen(workoutsProvider, (_, _) {});
    final trainings = await container.read(workoutsProvider.future);
    container.dispose();
    return trainings;
  }

  Future<List<String>> exercises() async => [
    for (final exercise in (await trainings()).first.exercises)
      '${exercise.exerciseName} ${formatTarget(exercise)}',
  ];

  ExerciseForm form(
    String name, [
    int? sets,
    int? repsMin,
    int? repsMax,
    int? durationSec,
    int? distanceM,
  ]) => (
    name: name,
    sets: sets,
    repsMin: repsMin,
    repsMax: repsMax,
    durationSec: durationSec,
    distanceM: distanceM,
  );

  test('the six ready workouts are added once, in order', () async {
    await addStarterWorkouts(db, SessionType.strength);
    await addStarterWorkouts(db, SessionType.strength);

    final saved = await trainings();
    expect([for (final t in saved) t.exercises.length], [6, 6, 5, 6, 6, 5]);
    expect(saved.first.exercises.first.exerciseName, 'Supino reto com barra');
    expect(formatTarget(saved.first.exercises.first), '4 × 4–6');
    expect(saved.last.workout.name, 'Pernas e terra');
  });

  test('workouts can be added, renamed, reordered and deleted', () async {
    Future<List<String>> names() async => [
      for (final training in await trainings()) training.workout.name,
    ];
    final push = await addWorkout(db, SessionType.strength, 'Push');
    final pull = await addWorkout(db, SessionType.strength, 'Pull');
    expect(await names(), ['Push', 'Pull']);

    await renameWorkout(db, push, 'Peito');
    await reorderWorkouts(db, [pull, push]);
    expect(await names(), ['Pull', 'Peito']);

    await setWorkoutDeleted(db, pull, deleted: true);
    expect(await names(), ['Peito']);
    await setWorkoutDeleted(db, pull, deleted: false);
    expect(await names(), ['Pull', 'Peito']);
  });

  test('exercises can be added, changed, reordered and deleted', () async {
    final workout = await addWorkout(db, SessionType.strength, 'Peito');
    await addExercise(db, workout, form('Supino', 4, 4, 6));
    await addExercise(db, workout, form('Prancha', 3));
    expect(await exercises(), ['Supino 4 × 4–6', 'Prancha 3 séries']);

    final [bench, plank] = (await trainings()).first.exercises;
    await changeExercise(db, bench.id, form('Crucifixo', 3, 12, 12));
    await reorderExercises(db, [plank.id, bench.id]);
    expect(await exercises(), ['Prancha 3 séries', 'Crucifixo 3 × 12']);

    await setExerciseDeleted(db, plank.id, deleted: true);
    expect(await exercises(), ['Crucifixo 3 × 12']);
    await setExerciseDeleted(db, plank.id, deleted: false);
    expect(await exercises(), ['Prancha 3 séries', 'Crucifixo 3 × 12']);
  });

  test('the database refuses impossible targets', () async {
    final workout = await addWorkout(db, SessionType.strength, 'Peito');
    for (final wrong in [
      form(' '),
      form('Supino', 0),
      form('Supino', 4, 6, 4),
      form('Supino', 4, 6),
    ]) {
      await expectLater(
        addExercise(db, workout, wrong),
        throwsA(isA<SqliteException>()),
      );
    }
  });

  test('cardio counts time and distance, and shows its total', () async {
    final run = await addWorkout(db, SessionType.cardio, 'Corrida');
    await addExercise(db, run, form('Andar', null, null, null, 300));
    await addExercise(db, run, form('Tiro', 8, null, null, 30));
    await addExercise(db, run, form('Correr', null, null, null, null, 2500));
    expect(await exercises(), [
      'Andar 5 min',
      'Tiro 8 × 30 s',
      'Correr 2,5 km',
    ]);
    expect(
      workoutSummary((await trainings()).first),
      '3 etapas · 9 min · 2,5 km',
    );
  });

  test('each type has its own ready workouts', () async {
    for (final type in SessionType.values) {
      await addStarterWorkouts(db, type);
    }
    final saved = await trainings();
    expect(
      [
        for (final t in saved)
          if (t.workout.sessionType != SessionType.strength)
            '${t.workout.name}: ${workoutSummary(t)}',
      ],
      [
        'HIIT: 4 etapas · 31 min',
        'Sprint: 4 etapas · 29 min',
        'Corrida leve: 3 etapas · 40 min',
        'Abdominal: 4 exercícios · 12 séries',
        'Alongamento: 6 exercícios · 12 séries',
      ],
    );
  });

  test('a backup brings the workouts back', () async {
    for (final type in SessionType.values) {
      await addStarterWorkouts(db, type);
    }
    final before = await trainings();
    final backup = await createBackup(db);
    await db.close();

    db = openDatabase();
    await restoreBackup(db, backup);
    final after = await trainings();
    expect(
      [for (final t in after) t.workout],
      [for (final t in before) t.workout],
    );
    expect(
      [for (final t in after) ...t.exercises],
      [for (final t in before) ...t.exercises],
    );
  });

  test('a phone with version 2 gets the workouts after updating', () async {
    await db.close();
    db = openDatabase('PRAGMA user_version = 2');
    await addStarterWorkouts(db, SessionType.cardio);
    expect(await trainings(), hasLength(3));
  });

  test('a phone with version 3 keeps its workouts after updating', () async {
    await db.close();
    const common = '''
      id TEXT NOT NULL PRIMARY KEY, created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL, deleted_at TEXT, position INTEGER NOT NULL''';
    const at = "'2026-12-16T08:00:00.000Z', '2026-12-16T08:00:00.000Z', NULL";
    db = openDatabase('''
      CREATE TABLE workouts ($common, name TEXT NOT NULL);
      CREATE TABLE workout_exercises (
        $common, workout_id TEXT NOT NULL, exercise_name TEXT NOT NULL,
        sets INTEGER, reps_min INTEGER, reps_max INTEGER
      );
      INSERT INTO workouts VALUES ('w', $at, 0, 'Peito');
      INSERT INTO workout_exercises VALUES ('e', $at, 0, 'w', 'Supino', 4, 4, 6);
      PRAGMA user_version = 3;
    ''');
    final saved = (await trainings()).single;
    expect(saved.workout.sessionType, SessionType.strength);
    expect(await exercises(), ['Supino 4 × 4–6']);
  });
}
