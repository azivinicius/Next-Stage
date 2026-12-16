import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/local_database.dart';

void main() {
  group('tables', () {
    late LocalDatabase db;
    setUp(() => db = LocalDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    final rejected = throwsA(isA<SqliteException>());

    test('a new record gets a UUIDv7 and its timestamps', () async {
      final row = await db
          .into(db.measurements)
          .insertReturning(
            MeasurementsCompanion.insert(
              localDate: '2026-12-16',
              weightKg: const Value(80.5),
            ),
          );
      expect(row.id[14], '7');
      expect(row.weightKg, 80.5);
      expect(row.deletedAt, isNull);
    });

    test('one steps record per day, unless the old one was deleted', () async {
      final steps = StepEntriesCompanion.insert(
        localDate: '2026-12-16',
        steps: 8000,
      );
      final first = await db.into(db.stepEntries).insertReturning(steps);
      await expectLater(db.into(db.stepEntries).insert(steps), rejected);

      await (db.update(db.stepEntries)..where((t) => t.id.equals(first.id)))
          .write(StepEntriesCompanion(deletedAt: Value(DateTime.now())));
      await db.into(db.stepEntries).insert(steps);
    });

    test('invalid values are rejected', () async {
      await expectLater(
        db
            .into(db.sleepEntries)
            .insert(
              SleepEntriesCompanion.insert(
                localDate: '2026-02-30',
                durationMin: 450,
              ),
            ),
        rejected,
      );
      await expectLater(
        db
            .into(db.sleepEntries)
            .insert(
              SleepEntriesCompanion.insert(
                localDate: '2026-12-16',
                durationMin: 2000,
              ),
            ),
        rejected,
      );
      await expectLater(
        db
            .into(db.measurements)
            .insert(MeasurementsCompanion.insert(localDate: '2026-12-16')),
        rejected,
      );
    });
  });

  test('the file is encrypted and opens only with its key', () async {
    final folder = await Directory.systemTemp.createTemp();
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/test.sqlite');
    LocalDatabase open(String key) =>
        LocalDatabase(NativeDatabase(file, setup: encryptedWith(key).setup));

    final db = open('right');
    await db
        .into(db.stepEntries)
        .insert(
          StepEntriesCompanion.insert(localDate: '2026-12-16', steps: 8000),
        );
    await db.close();

    final header = String.fromCharCodes((await file.readAsBytes()).take(15));
    expect(header, isNot('SQLite format 3'));

    final wrong = open('wrong');
    await expectLater(
      wrong.select(wrong.stepEntries).get(),
      throwsA(isA<SqliteException>()),
    );
    await wrong.close();

    final again = open('right');
    expect(await again.select(again.stepEntries).get(), hasLength(1));
    await again.close();
  });
}
