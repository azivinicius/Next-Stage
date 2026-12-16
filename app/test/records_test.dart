import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/local_database.dart';
import 'package:next_stage/data/records.dart';

void main() {
  group('database', () {
    late LocalDatabase db;

    setUp(() {
      db = LocalDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
    });
    tearDown(() => db.close());

    // What the screen would show if it opened now.
    Future<History> history() async {
      final container = ProviderContainer(
        overrides: [localDatabaseProvider.overrideWithValue(db)],
      );
      container.listen(historyProvider, (_, _) {});
      final history = await container.read(historyProvider.future);
      container.dispose();
      return history;
    }

    test('saving again corrects the day instead of adding a record', () async {
      for (final (metric, first, second) in [
        (Metric.weight, 80.5, 80.1),
        (Metric.sleep, 400, 450),
        (Metric.steps, 5000, 8000),
      ]) {
        await saveRecord(db, metric, '2026-12-16', first);
        await saveRecord(db, metric, '2026-12-16', second);
        expect((await history())[metric], {'2026-12-16': second});
      }
      expect(await db.select(db.measurements).get(), hasLength(1));
    });

    test('a deleted record disappears and can be saved again', () async {
      for (final (metric, value) in [
        (Metric.weight, 80.5),
        (Metric.sleep, 450),
        (Metric.steps, 8000),
      ]) {
        await saveRecord(db, metric, '2026-12-16', value);
        await deleteRecord(db, metric, '2026-12-16');
        expect((await history())[metric], isEmpty);
        await saveRecord(db, metric, '2026-12-16', value);
        expect((await history())[metric], {'2026-12-16': value});
      }
    });
  });

  test('the 7-day average needs 3 weights and ignores older days', () {
    final weights = {'2026-12-09': 100, '2026-12-10': 82, '2026-12-14': 81};
    final day = DateTime(2026, 12, 16);
    expect(weekAverage(weights, day), isNull);
    expect(weekAverage({...weights, '2026-12-16': 80}, day), 81);
  });

  test('typed values are read and checked', () {
    expect(parseRecord(Metric.weight, ['80,55']), 80.6);
    expect(parseRecord(Metric.weight, ['80.5']), 80.5);
    expect(parseRecord(Metric.weight, ['805']), isNull);
    expect(parseRecord(Metric.weight, ['']), isNull);
    expect(parseRecord(Metric.sleep, ['7', '20']), 440);
    expect(parseRecord(Metric.sleep, ['8', '']), 480);
    expect(parseRecord(Metric.sleep, ['7', '75']), isNull);
    expect(parseRecord(Metric.sleep, ['', '']), isNull);
    expect(parseRecord(Metric.steps, ['8.450']), 8450);
    expect(parseRecord(Metric.steps, ['-1']), isNull);
  });

  test('values are shown the Brazilian way', () {
    expect(formatRecord(Metric.weight, 80), '80,0');
    expect(formatRecord(Metric.sleep, 425), '7 h 05');
    expect(formatRecord(Metric.steps, 500), '500');
    expect(formatRecord(Metric.steps, 12345), '12.345');
  });
}
