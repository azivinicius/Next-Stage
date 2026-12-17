import 'dart:math';

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/local_database.dart';
import 'package:next_stage/data/records.dart';
import 'package:next_stage/data/week.dart';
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

  // What a screen would show if it opened now.
  Future<List<T>> read<T>(StreamProvider<List<T>> provider) async {
    final container = ProviderContainer(
      overrides: [localDatabaseProvider.overrideWithValue(db)],
    );
    container.listen(provider, (_, _) {});
    final value = await container.read(provider.future);
    container.dispose();
    return value;
  }

  setUp(() async {
    db = openDatabase();
    for (final type in SessionType.values) {
      await addStarterWorkouts(db, type);
    }
  });
  tearDown(() => db.close());

  // The slot of a ready workout, found by its name.
  Future<PlanSlot> slot(String name, int weekday, int minute) async {
    final trainings = await read(workoutsProvider);
    final training = trainings.firstWhere((t) => t.workout.name == name);
    return (
      id: '$name $weekday',
      workoutId: training.workout.id,
      weekday: weekday,
      minute: minute,
    );
  }

  test('only what tires the legs clashes with leg day', () async {
    final trainings = await read(workoutsProvider);
    final legs = await slot('Pernas', 3, 1140);

    Future<List<String>> clashes(String name, int weekday, int minute) async {
      final other = await slot(name, weekday, minute);
      return [
        for (final c in findClashes([legs, other], trainings)) c.text,
      ];
    }

    expect(await clashes('Sprint', 3, 330), [
      'Sprint e Pernas brigam na quarta',
    ]);
    expect(await clashes('HIIT', 2, 330), [
      'HIIT cansa as pernas para o treino na quarta',
    ]);
    expect(await clashes('Abdominal', 3, 1080), [
      'Abdominal antes de Pernas na quarta',
    ]);
    expect(await clashes('Abdominal', 3, 1215), isEmpty);
    expect(await clashes('Corrida leve', 3, 330), isEmpty);
    expect(await clashes('Sprint', 4, 330), isEmpty);
    expect(await clashes('Alongamento', 3, 1080), isEmpty);
  });

  test('solving a clash keeps every training', () async {
    final trainings = await read(workoutsProvider);
    for (final name in ['Sprint', 'Abdominal']) {
      final week = [await slot(name, 3, 330), await slot('Pernas', 3, 1140)];
      final clash = findClashes(week, trainings).single;
      final solved = solveClash(week, trainings, clash);
      expect(findClashes(solved, trainings), isEmpty);
      expect({for (final s in solved) s.id}, {for (final s in week) s.id});
    }
  });

  test('a suggested or shuffled week fits and does not clash', () async {
    final trainings = await read(workoutsProvider);
    final random = Random(7);
    var week = suggestWeek(trainings, random);
    expect(week, hasLength(17));
    for (var i = 0; i < 20; i++) {
      expect(findClashes(week, trainings), isEmpty);
      for (var day = 1; day <= 7; day++) {
        expect(
          week.where((s) => s.weekday == day).length,
          lessThanOrEqualTo(maxPerDay),
        );
      }
      week = shuffleWeek(week, trainings, random);
    }
  });

  test('a full day only accepts a swap', () async {
    final full = [
      await slot('HIIT', 1, 330),
      await slot('Costas e bíceps', 1, 1140),
      await slot('Abdominal', 1, 1215),
    ];
    final moving = await slot('Sprint', 2, 360);
    final week = [...full, moving];
    expect(placeSlot(week, moving, 1), isNull);

    final swapped = placeSlot(week, moving, 1, onto: full.first)!;
    final byId = {for (final s in swapped) s.id: s};
    expect((byId['Sprint 2']!.weekday, byId['Sprint 2']!.minute), (1, 330));
    expect((byId['HIIT 1']!.weekday, byId['HIIT 1']!.minute), (2, 360));
  });

  test('each change of the board is saved, and so is undoing it', () async {
    Future<List<(int, int)>> saved() async => [
      for (final s in await read(weekProvider)) (s.weekday, s.minute),
    ];
    final hiit = await slot('HIIT', 1, 330);
    await saveWeek(db, [hiit]);

    final container = ProviderContainer(
      overrides: [localDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    container.listen(weekProvider, (_, _) {});
    await container.read(weekProvider.future);
    final history = container.read(weekHistoryProvider.notifier);

    await history.change([await slot('HIIT', 5, 330)]);
    expect(await saved(), [(5, 330)]);
    await history.change([]);
    expect(await saved(), isEmpty);
    await history.undo();
    expect(await saved(), [(5, 330)]);
    await history.undo();
    expect(await saved(), [(1, 330)]);
  });

  test('a day shows all its trainings, also after changing the week', () async {
    final now = DateTime.now();
    Future<List<String>> names() async => [
      for (final t in await read(dayWorkoutsProvider(dayKey(now))))
        '${t.workout.name} ${t.done}',
    ];
    final hiit = await slot('HIIT', now.weekday, 330);
    final legs = await slot('Pernas', now.weekday, 1140);
    final abs = await slot('Abdominal', now.weekday, 1215);
    await saveWeek(db, [abs, hiit, legs]);
    expect(await names(), ['HIIT false', 'Pernas false', 'Abdominal false']);

    final first = (await read(dayWorkoutsProvider(dayKey(now)))).first;
    await setWorkoutDone(db, first, dayKey(now), done: true);
    // Taking it out and putting it back keeps the check mark.
    await saveWeek(db, [legs]);
    expect(await names(), ['HIIT true', 'Pernas false']);
    await saveWeek(db, [hiit, legs]);
    expect(await names(), ['HIIT true', 'Pernas false']);
  });

  test('saving the week again only changes what moved', () async {
    await saveWeek(db, [
      await slot('HIIT', 1, 330),
      await slot('Pernas', 3, 600),
    ]);
    final [hiit, legs] = (await read(weekProvider))
      ..sort((a, b) => a.weekday - b.weekday);
    await saveWeek(db, [
      hiit,
      (id: legs.id, workoutId: legs.workoutId, weekday: 4, minute: 600),
    ]);

    final saved = await read(weekProvider);
    expect(saved, contains(hiit));
    expect({for (final s in saved) s.weekday}, {1, 4});
  });

  test('a training is marked as done, and unmarked', () async {
    final now = DateTime.now();
    final today = dayKey(now);
    await saveWeek(db, [await slot('HIIT', now.weekday, 330)]);

    Future<DayWorkout> training() async =>
        (await read(dayWorkoutsProvider(today))).single;
    expect((await training()).done, isFalse);
    await setWorkoutDone(db, await training(), today, done: true);
    expect((await training()).done, isTrue);
    await setWorkoutDone(db, await training(), today, done: false);
    expect((await training()).done, isFalse);
  });

  test('past days keep the plan they had', () async {
    final now = DateTime.now();
    final lastWeek = dayKey(addDays(now, -7));
    final before = await slot('HIIT', now.weekday, 330);
    await saveWeek(db, [before]);
    // The week did not exist seven days ago.
    expect(await read(dayWorkoutsProvider(lastWeek)), isEmpty);

    // Now as if the app had been used since a month ago.
    final old = Value(addDays(now, -30).toUtc());
    await db.update(db.workouts).write(WorkoutsCompanion(createdAt: old));
    await db
        .update(db.plannedWorkouts)
        .write(PlannedWorkoutsCompanion(createdAt: old));
    final done = (await read(dayWorkoutsProvider(dayKey(now)))).single;
    await setWorkoutDone(db, done, dayKey(now), done: true);

    // Changing the week today keeps last week and what was already done.
    await saveWeek(db, []);
    expect(
      (await read(dayWorkoutsProvider(lastWeek))).single.workout.name,
      'HIIT',
    );
    expect((await read(dayWorkoutsProvider(dayKey(now)))).single.done, isTrue);
  });

  test('a phone with version 4 gets the week after updating', () async {
    await db.close();
    db = openDatabase('PRAGMA user_version = 4');
    expect(await db.select(db.plannedWorkouts).get(), isEmpty);
    expect(await db.select(db.workoutSessions).get(), isEmpty);
  });
}
