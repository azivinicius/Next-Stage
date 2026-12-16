import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:next_stage/data/records.dart';
import 'package:next_stage/main.dart';

void main() {
  final today = addDays(DateTime.now(), 0);

  Future<void> openApp(WidgetTester tester, History history) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyProvider.overrideWith((ref) => Stream.value(history)),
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
}
