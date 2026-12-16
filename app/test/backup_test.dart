import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/backup.dart';
import 'package:next_stage/data/local_database.dart';

void main() {
  late LocalDatabase oldPhone;
  late LocalDatabase newPhone;

  setUp(() async {
    oldPhone = LocalDatabase(NativeDatabase.memory());
    newPhone = LocalDatabase(NativeDatabase.memory());
    await oldPhone
        .into(oldPhone.measurements)
        .insert(
          MeasurementsCompanion.insert(
            localDate: '2026-12-16',
            weightKg: const Value(80.5),
          ),
        );
    await oldPhone
        .into(oldPhone.stepEntries)
        .insert(
          StepEntriesCompanion.insert(
            localDate: '2026-12-16',
            steps: 8000,
            deletedAt: Value(DateTime.utc(2026, 12, 16, 20)),
          ),
        );
  });

  tearDown(() async {
    await oldPhone.close();
    await newPhone.close();
  });

  test('a backup restores every record, deleted ones included', () async {
    await restoreBackup(newPhone, await createBackup(oldPhone));

    expect(
      await newPhone.select(newPhone.measurements).get(),
      await oldPhone.select(oldPhone.measurements).get(),
    );
    expect(
      await newPhone.select(newPhone.stepEntries).get(),
      await oldPhone.select(oldPhone.stepEntries).get(),
    );
  });

  test('an app with records refuses to restore', () async {
    final backup = await createBackup(oldPhone);
    await expectLater(restoreBackup(oldPhone, backup), throwsStateError);
    expect(await oldPhone.select(oldPhone.measurements).get(), hasLength(1));
  });

  test('a file with one bad record restores nothing', () async {
    final backup = await createBackup(oldPhone);
    await expectLater(
      restoreBackup(newPhone, backup.replaceFirst('8000', '-1')),
      throwsA(isA<SqliteException>()),
    );
    expect(await newPhone.select(newPhone.measurements).get(), isEmpty);
  });
}
