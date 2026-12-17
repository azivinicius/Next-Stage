import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:next_stage/data/local_database.dart';
import 'package:next_stage/data/profile.dart';
import 'package:next_stage/data/records.dart';
import 'package:next_stage/data/week.dart';
import 'package:next_stage/data/workouts.dart';
import 'package:next_stage/main.dart';
import 'package:next_stage/screens/avatar.dart';

// Keeps the changes of the board away from the database.
class _UnsavedHistory extends WeekHistory {
  @override
  Future<void> save(List<PlanSlot> week) async {}
}

void main() {
  final today = addDays(DateTime.now(), 0);
  final noRecords = {
    for (final metric in Metric.values) metric: <String, num>{},
  };

  // "Hoje" is also the name of a tab, so look for it only at the top.
  Finder title(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  Future<void> openApp(
    WidgetTester tester,
    History history, [
    List<Training> trainings = const [],
    List<PlanSlot> week = const [],
  ]) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyProvider.overrideWith((ref) => Stream.value(history)),
          heightProvider.overrideWith((ref) => Stream.value(180)),
          workoutsProvider.overrideWith((ref) => Stream.value(trainings)),
          weekProvider.overrideWith((ref) => Stream.value(week)),
          weekHistoryProvider.overrideWith(_UnsavedHistory.new),
          dayWorkoutsProvider.overrideWith(
            (ref, day) => Stream.value([
              for (final slot in week)
                if (slot.weekday == DateTime.parse(day).weekday)
                  (
                    plannedId: slot.id,
                    workout: trainings
                        .firstWhere((t) => t.workout.id == slot.workoutId)
                        .workout,
                    minute: slot.minute,
                    done: false,
                  ),
            ]),
          ),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('opens on today and moves to yesterday and back', (tester) async {
    await openApp(tester, {
      Metric.weight: {dayKey(today): 80.5, dayKey(addDays(today, -1)): 81.2},
      Metric.sleep: {},
      Metric.steps: {},
    });
    expect(title('Hoje'), findsOneWidget);
    expect(find.text('80,5'), findsOneWidget);

    await tester.fling(find.text('Peso'), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(title('Ontem'), findsOneWidget);
    expect(find.text('81,2'), findsOneWidget);

    await tester.fling(find.text('Peso'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(title('Hoje'), findsOneWidget);
  });

  testWidgets('an invalid weight shows the error and keeps the sheet open', (
    tester,
  ) async {
    await openApp(tester, noRecords);

    await tester.tap(find.text('Registrar peso'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '805');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Digite um peso entre 30 e 300 kg.'), findsOneWidget);
  });

  testWidgets('the avatar opens the evolution, week by week', (tester) async {
    await openApp(tester, {
      Metric.weight: {dayKey(addDays(today, -14)): 90, dayKey(today): 88},
      Metric.sleep: {},
      Metric.steps: {},
    });

    await tester.tap(find.byType(Avatar));
    await tester.pumpAndSettle();
    expect(find.text('Sua evolução'), findsOneWidget);
    expect(find.byType(Avatar), findsNWidgets(2));
    expect(find.text('88,0 kg'), findsOneWidget);

    await tester.drag(find.byType(Slider), const Offset(-800, 0));
    await tester.pumpAndSettle();
    expect(find.text('Semana 0'), findsOneWidget);
    expect(find.text('88,0 kg'), findsNothing);
  });

  testWidgets('without workouts, it offers the six ready ones', (tester) async {
    await openApp(tester, noRecords);
    await tester.tap(find.text('Treinos'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar fichas A–F'), findsOneWidget);

    await tester.tap(find.text('Cardio'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhum cardio ainda'), findsOneWidget);
  });

  testWidgets('a workout opens, and an exercise is checked before saving', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 16);
    final workout = Workout(
      id: 'workout',
      createdAt: now,
      updatedAt: now,
      sessionType: SessionType.strength,
      name: 'Peito',
      position: 0,
    );
    final exercise = WorkoutExercise(
      id: 'exercise',
      createdAt: now,
      updatedAt: now,
      workoutId: workout.id,
      exerciseName: 'Supino',
      position: 0,
      sets: 4,
      repsMin: 4,
      repsMax: 6,
    );
    await openApp(tester, noRecords, [
      (workout: workout, exercises: [exercise]),
    ]);

    await tester.tap(find.text('Treinos'));
    await tester.pumpAndSettle();
    expect(find.text('1 exercício · 4 séries'), findsOneWidget);

    await tester.tap(find.text('Peito'));
    await tester.pumpAndSettle();
    expect(find.text('4 × 4–6'), findsOneWidget);

    await tester.tap(find.text('Supino'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Séries'), '50');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('As séries vão de 1 a 20.'), findsOneWidget);
  });

  Training training(SessionType type, String name) => (
    workout: Workout(
      id: name,
      createdAt: today,
      updatedAt: today,
      sessionType: type,
      name: name,
      position: 0,
    ),
    exercises: [],
  );
  final trainings = [
    training(SessionType.cardio, 'Sprint'),
    training(SessionType.strength, 'Pernas'),
  ];
  PlanSlot slot(String workoutId, int weekday, int minute) => (
    id: '$workoutId $weekday',
    workoutId: workoutId,
    weekday: weekday,
    minute: minute,
  );

  testWidgets('Hoje shows only the trainings of the day', (tester) async {
    await openApp(tester, noRecords, trainings, [
      slot('Sprint', today.weekday, 330),
      slot('Pernas', today.weekday % 7 + 1, 1140),
    ]);
    expect(find.text('Treinos de hoje'), findsOneWidget);
    expect(find.text('Sprint'), findsOneWidget);
    expect(find.text('05:30'), findsOneWidget);
    expect(find.text('Pernas'), findsNothing);
  });

  testWidgets('dragging a training to another day ends the clash', (
    tester,
  ) async {
    // The size of a phone, so that the whole board fits.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.8125;
    addTearDown(tester.view.reset);

    await openApp(tester, noRecords, trainings, [
      slot('Sprint', 3, 330),
      slot('Pernas', 3, 1140),
    ]);
    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    expect(find.text('Sprint e Pernas brigam na quarta'), findsOneWidget);

    await tester.drag(find.text('Sprint'), const Offset(0, 75));
    await tester.pumpAndSettle();
    expect(find.text('Tudo combina!'), findsOneWidget);

    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text('Sprint e Pernas brigam na quarta'), findsOneWidget);
  });
}
