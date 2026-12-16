import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:next_stage/data/profile.dart';
import 'package:next_stage/data/records.dart';
import 'package:next_stage/main.dart';
import 'package:next_stage/screens/avatar.dart';

void main() {
  final today = addDays(DateTime.now(), 0);

  Future<void> openApp(WidgetTester tester, History history) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyProvider.overrideWith((ref) => Stream.value(history)),
          heightProvider.overrideWith((ref) => Stream.value(180)),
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
    expect(find.text('Hoje'), findsOneWidget);
    expect(find.text('80,5'), findsOneWidget);

    await tester.fling(find.text('Sono'), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Ontem'), findsOneWidget);
    expect(find.text('81,2'), findsOneWidget);

    await tester.fling(find.text('Sono'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Hoje'), findsOneWidget);
  });

  testWidgets('an invalid weight shows the error and keeps the sheet open', (
    tester,
  ) async {
    await openApp(tester, {for (final metric in Metric.values) metric: {}});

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
}
