import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'local_database.dart';
import 'records.dart';
import 'workouts.dart';

// A training on a day (1 is Monday) and at a time, in minutes after midnight.
typedef PlanSlot = ({String id, String workoutId, int weekday, int minute});

// Two trainings that get in each other's way. The first is the one to move.
typedef Clash = ({PlanSlot first, PlanSlot second, String text});

const maxPerDay = 3;
const weekdayNames = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];

// The week as it is saved.
final weekProvider = StreamProvider<List<PlanSlot>>((ref) {
  final db = ref.watch(localDatabaseProvider);
  final query =
      db.select(db.plannedWorkouts).join([
        innerJoin(
          db.workouts,
          db.workouts.id.equalsExp(db.plannedWorkouts.workoutId),
        ),
      ])..where(
        db.plannedWorkouts.deletedAt.isNull() & db.workouts.deletedAt.isNull(),
      );
  return query.watch().map(
    (rows) => [
      for (final row in rows) _slotOf(row.readTable(db.plannedWorkouts)),
    ],
  );
});

// The weeks of this visit, oldest first, so that every change can be undone.
// The last one is on the board. It is empty until something changes.
final weekHistoryProvider = NotifierProvider<WeekHistory, List<List<PlanSlot>>>(
  WeekHistory.new,
);

class WeekHistory extends Notifier<List<List<PlanSlot>>> {
  @override
  List<List<PlanSlot>> build() => const [];

  Future<void> change(List<PlanSlot> week) {
    state = [
      if (state.isEmpty) ref.read(weekProvider).value ?? const [] else ...state,
      week,
    ];
    return save(week);
  }

  Future<void> undo() {
    state = state.sublist(0, state.length - 1);
    return save(state.last);
  }

  Future<void> save(List<PlanSlot> week) =>
      saveWeek(ref.read(localDatabaseProvider), week);
}

// The week on the board: the last change or, without changes, the one in use.
final boardProvider = Provider<List<PlanSlot>>((ref) {
  final week =
      ref.watch(weekHistoryProvider).lastOrNull ??
      ref.watch(weekProvider).value ??
      const <PlanSlot>[];
  final trainings = ref.watch(workoutsProvider).value ?? const <Training>[];
  final ids = {for (final training in trainings) training.workout.id};
  // A training deleted in Treinos also leaves the board.
  return [
    for (final slot in week)
      if (ids.contains(slot.workoutId)) slot,
  ];
});

// Only touches what changed. The ids of the board do not matter here.
Future<void> saveWeek(LocalDatabase db, List<PlanSlot> week) {
  return db.transaction(() async {
    final now = DateTime.now();
    final updatedAt = Value(now.toUtc());
    final midnight = DateTime(now.year, now.month, now.day).toUtc();
    final missing = [...week];
    final deletedToday = <PlannedWorkout>[];

    Future<void> setDeleted(PlannedWorkout row, DateTime? deletedAt) =>
        (db.update(
          db.plannedWorkouts,
        )..where((t) => t.id.equals(row.id))).write(
          PlannedWorkoutsCompanion(
            deletedAt: Value(deletedAt),
            updatedAt: updatedAt,
          ),
        );

    final rows =
        await (db.select(db.plannedWorkouts)..where(
              (t) =>
                  t.deletedAt.isNull() |
                  t.deletedAt.isBiggerOrEqualValue(midnight),
            ))
            .get();
    for (final row in rows) {
      if (row.deletedAt != null) {
        deletedToday.add(row);
        continue;
      }
      final index = missing.indexWhere((slot) => _isSame(row, slot));
      if (index >= 0) {
        missing.removeAt(index);
      } else {
        await setDeleted(row, now.toUtc());
      }
    }
    for (final slot in missing) {
      // Putting back what left today brings the same row, with its check mark.
      final index = deletedToday.indexWhere((row) => _isSame(row, slot));
      if (index >= 0) {
        await setDeleted(deletedToday.removeAt(index), null);
        continue;
      }
      await db
          .into(db.plannedWorkouts)
          .insert(
            PlannedWorkoutsCompanion.insert(
              workoutId: slot.workoutId,
              weekday: slot.weekday,
              startMin: slot.minute,
            ),
          );
    }
  });
}

bool _isSame(PlannedWorkout row, PlanSlot slot) =>
    row.workoutId == slot.workoutId &&
    row.weekday == slot.weekday &&
    row.startMin == slot.minute;

PlanSlot _slotOf(PlannedWorkout row) => (
  id: row.id,
  workoutId: row.workoutId,
  weekday: row.weekday,
  minute: row.startMin,
);

// A training of one date, for the Hoje screen.
typedef DayWorkout = ({
  String plannedId,
  Workout workout,
  int minute,
  bool done,
});

// The trainings of a date, written as YYYY-MM-DD: the ones that were done and
// the ones planned at that time.
final dayWorkoutsProvider = StreamProvider.family<List<DayWorkout>, String>((
  ref,
  day,
) {
  final db = ref.watch(localDatabaseProvider);
  final query =
      db.select(db.plannedWorkouts).join([
          innerJoin(
            db.workouts,
            db.workouts.id.equalsExp(db.plannedWorkouts.workoutId),
          ),
          leftOuterJoin(
            db.workoutSessions,
            db.workoutSessions.plannedWorkoutId.equalsExp(
                  db.plannedWorkouts.id,
                ) &
                db.workoutSessions.localDate.equals(day) &
                db.workoutSessions.deletedAt.isNull(),
          ),
        ])
        ..where(db.plannedWorkouts.weekday.equals(DateTime.parse(day).weekday))
        ..orderBy([OrderingTerm.asc(db.plannedWorkouts.startMin)]);
  return query.watch().map((rows) {
    final trainings = <DayWorkout>[];
    for (final row in rows) {
      final planned = row.readTable(db.plannedWorkouts);
      final workout = row.readTable(db.workouts);
      final done = row.readTableOrNull(db.workoutSessions) != null;
      if (done ||
          _existedOn(day, planned.createdAt, planned.deletedAt) &&
              _existedOn(day, workout.createdAt, workout.deletedAt)) {
        trainings.add((
          plannedId: planned.id,
          workout: workout,
          minute: planned.startMin,
          done: done,
        ));
      }
    }
    return trainings;
  });
});

bool _existedOn(String day, DateTime created, DateTime? deleted) =>
    dayKey(created.toLocal()).compareTo(day) <= 0 &&
    (deleted == null || dayKey(deleted.toLocal()).compareTo(day) > 0);

Future<void> setWorkoutDone(
  LocalDatabase db,
  DayWorkout training,
  String day, {
  required bool done,
}) {
  final now = Value(DateTime.now().toUtc());
  return db.transaction(() async {
    // Clearing first means that a double tap never leaves two records.
    await (db.update(db.workoutSessions)..where(
          (t) =>
              t.plannedWorkoutId.equals(training.plannedId) &
              t.localDate.equals(day) &
              t.deletedAt.isNull(),
        ))
        .write(WorkoutSessionsCompanion(deletedAt: now, updatedAt: now));
    if (!done) return;
    await db
        .into(db.workoutSessions)
        .insert(
          WorkoutSessionsCompanion.insert(
            localDate: day,
            workoutId: training.workout.id,
            plannedWorkoutId: Value(training.plannedId),
          ),
        );
  });
}

String formatMinute(int minute) =>
    '${'${minute ~/ 60}'.padLeft(2, '0')}:${'${minute % 60}'.padLeft(2, '0')}';

// The app never asks how hard a training is: it reads the names.
bool _mentions(Training training, List<String> words) {
  final names = [
    training.workout.name,
    for (final exercise in training.exercises) exercise.exerciseName,
  ].join(' ').toLowerCase();
  return words.any(names.contains);
}

bool isHardCardio(Training training) =>
    training.workout.sessionType == SessionType.cardio &&
    _mentions(training, ['hiit', 'sprint', 'tiro', 'forte', 'ladeira']);

bool isLegs(Training training) =>
    training.workout.sessionType == SessionType.strength &&
    _mentions(training, [
      'perna',
      'agachamento',
      'leg press',
      'terra',
      'extensora',
      'flexora',
      'afundo',
      'búlgaro',
      'hack',
      'stiff',
    ]);

bool isAbs(Training training) =>
    training.workout.sessionType == SessionType.core &&
    !training.workout.name.toLowerCase().contains('along');

const _inDay = [
  'na segunda',
  'na terça',
  'na quarta',
  'na quinta',
  'na sexta',
  'no sábado',
  'no domingo',
];

// Only the legs clash: hard running and leg day use the same muscles, and a
// tired core makes squats and deadlifts worse.
List<Clash> findClashes(List<PlanSlot> week, List<Training> trainings) {
  final byId = {
    for (final training in trainings) training.workout.id: training,
  };
  final clashes = <Clash>[];
  for (final second in week) {
    final legs = byId[second.workoutId];
    if (legs == null || !isLegs(legs)) continue;
    final day = _inDay[second.weekday - 1];
    for (final first in week) {
      final other = byId[first.workoutId];
      if (other == null) continue;
      final sameDay = first.weekday == second.weekday;
      final name = other.workout.name;
      final text = isHardCardio(other) && sameDay
          ? '$name e ${legs.workout.name} brigam $day'
          : isHardCardio(other) && first.weekday % 7 + 1 == second.weekday
          ? '$name cansa as pernas para o treino $day'
          : isAbs(other) && sameDay && first.minute < second.minute
          ? '$name antes de ${legs.workout.name} $day'
          : null;
      if (text != null) {
        clashes.add((first: first, second: second, text: text));
      }
    }
  }
  return clashes..sort((a, b) => a.first.weekday - b.first.weekday);
}

PlanSlot _at(PlanSlot slot, int weekday, int minute) =>
    (id: slot.id, workoutId: slot.workoutId, weekday: weekday, minute: minute);

List<PlanSlot> _swap(List<PlanSlot> week, PlanSlot a, PlanSlot b) => [
  for (final slot in week)
    if (slot == a)
      _at(a, b.weekday, b.minute)
    else if (slot == b)
      _at(b, a.weekday, a.minute)
    else
      slot,
];

// Puts a training on a day, whether it is new or already in the week. On a full
// day it swaps places with the one it was dropped on. Returns null when there
// is no room.
List<PlanSlot>? placeSlot(
  List<PlanSlot> week,
  PlanSlot slot,
  int weekday, {
  PlanSlot? onto,
}) {
  final others = week.where((s) => s.weekday == weekday && s.id != slot.id);
  if (others.length < maxPerDay) {
    return [
      for (final s in week)
        if (s.id != slot.id) s,
      _at(slot, weekday, slot.minute),
    ];
  }
  return onto == null || !week.contains(slot) ? null : _swap(week, slot, onto);
}

// Fixes one clash with the smallest change. It can return the same week when
// nothing helps.
List<PlanSlot> solveClash(
  List<PlanSlot> week,
  List<Training> trainings,
  Clash clash,
) {
  final byId = {
    for (final training in trainings) training.workout.id: training,
  };
  final (:first, :second, text: _) = clash;
  if (isAbs(byId[first.workoutId]!)) {
    // Abs go right after the legs.
    final later = min(second.minute + 75, 1439);
    return [
      for (final slot in week)
        slot == first ? _at(slot, slot.weekday, later) : slot,
    ];
  }

  SessionType typeOf(PlanSlot slot) =>
      byId[slot.workoutId]!.workout.sessionType;
  var best = week;
  var bestScore = findClashes(week, trainings).length * 10;
  for (var weekday = 1; weekday <= 7; weekday++) {
    if (weekday == first.weekday) continue;
    final sameType = week
        .where((s) => s.weekday == weekday && typeOf(s) == SessionType.cardio)
        .firstOrNull;
    final changed = sameType == null
        ? placeSlot(week, first, weekday)
        : _swap(week, first, sameType);
    if (changed == null) continue;
    // Fewer clashes first, then the nearest day.
    final score =
        findClashes(changed, trainings).length * 10 +
        (weekday - first.weekday).abs();
    if (score < bestScore) {
      best = changed;
      bestScore = score;
    }
  }
  return best;
}

// The same trainings on other days. Days are exchanged only inside each type,
// so each day keeps its number of trainings and its times.
List<PlanSlot> shuffleWeek(
  List<PlanSlot> week,
  List<Training> trainings,
  Random random,
) {
  final types = {
    for (final training in trainings)
      training.workout.id: training.workout.sessionType,
  };
  var best = week;
  var fewest = 1 << 30;
  for (var attempt = 0; attempt < 300 && fewest > 0; attempt++) {
    final shuffled = <PlanSlot>[];
    for (final type in SessionType.values) {
      final slots = [
        for (final slot in week)
          if (types[slot.workoutId] == type) slot,
      ];
      final places = [...slots]..shuffle(random);
      for (final (i, slot) in slots.indexed) {
        shuffled.add(_at(slot, places[i].weekday, places[i].minute));
      }
    }
    if (shuffled.toSet().containsAll(week)) continue;
    final clashes = findClashes(shuffled, trainings).length;
    if (clashes < fewest) {
      best = shuffled;
      fewest = clashes;
    }
  }
  return best;
}

// A first week made of the person's own trainings, from Monday to Saturday.
// Each hard cardio comes once and easy ones fill the other days.
List<PlanSlot> suggestWeek(List<Training> trainings, Random random) {
  List<Training> ofType(SessionType type) => [
    for (final training in trainings)
      if (training.workout.sessionType == type) training,
  ];
  final strength = ofType(SessionType.strength).take(6).toList();
  final cardio = ofType(SessionType.cardio);
  final hard = cardio.where(isHardCardio).take(2).toList();
  final easy = [
    for (final training in cardio)
      if (!isHardCardio(training)) training,
  ];
  final core = ofType(SessionType.core);
  final week = <PlanSlot>[
    for (final (i, training) in strength.indexed) newSlot(training, i + 1),
    for (final (i, training) in hard.indexed) newSlot(training, i + 1),
    if (easy.isNotEmpty)
      for (var i = hard.length; i < 5; i++)
        newSlot(easy[i % easy.length], i + 1),
    if (core.isNotEmpty)
      for (var i = 0; i < 6; i++) newSlot(core[i % core.length], i + 1),
  ];
  return shuffleWeek(week, trainings, random);
}

PlanSlot newSlot(Training training, int weekday) => (
  id: const Uuid().v7(),
  workoutId: training.workout.id,
  weekday: weekday,
  minute: switch (training.workout.sessionType) {
    SessionType.cardio => 5 * 60 + 30,
    SessionType.strength => 19 * 60,
    SessionType.core => 20 * 60 + 15,
  },
);
