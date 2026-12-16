import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/local_database.dart';
import 'package:next_stage/data/profile.dart';

void main() {
  test(
    'a phone with the first version keeps its data after updating',
    () async {
      final db = LocalDatabase(
        NativeDatabase.memory(
          setup: (raw) => raw.execute('''
          CREATE TABLE measurements (
            id TEXT NOT NULL PRIMARY KEY,
            local_date TEXT NOT NULL,
            recorded_at TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT,
            weight_kg REAL,
            waist_cm REAL
          );
          INSERT INTO measurements VALUES (
            '01a27ffa-0a16-7a3e-b3b2-f7250cb2f1da', '2026-12-16',
            '2026-12-16T08:00:00.000Z', '2026-12-16T08:00:00.000Z',
            '2026-12-16T08:00:00.000Z', NULL, 80.5, NULL
          );
          PRAGMA user_version = 1;
        '''),
        ),
      );
      addTearDown(db.close);

      await saveHeight(db, 180);
      expect((await db.select(db.measurements).getSingle()).weightKg, 80.5);
      expect((await db.select(db.profiles).getSingle()).heightCm, 180);
    },
  );

  test('saving the height again corrects it', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await saveHeight(db, 180);
    await saveHeight(db, 181);
    expect((await db.select(db.profiles).getSingle()).heightCm, 181);
  });

  test('the height can be typed in centimetres or metres', () {
    expect(parseHeight('181'), 181);
    expect(parseHeight('1,81'), 181);
    expect(parseHeight('18'), isNull);
    expect(parseHeight(''), isNull);
  });

  test('the avatar follows the average, not one day', () {
    final weights = {
      '2026-12-01': 90,
      '2026-12-14': 80,
      '2026-12-15': 81,
      '2026-12-16': 85,
    };
    expect(bodyWeight(weights, DateTime(2026, 12, 16)), 82);
    expect(bodyWeight(weights, DateTime(2026, 12, 10)), 90);
    expect(bodyWeight(weights, DateTime(2026, 11, 30)), isNull);
  });

  test('a leaner body gets a leaner image, within the images that exist', () {
    expect(avatarImage(108, 181), 'assets/avatar/fat_12_muscle_1.webp');
    expect(avatarImage(90, 181), 'assets/avatar/fat_7_muscle_1.webp');
    expect(avatarImage(200, 181), 'assets/avatar/fat_12_muscle_1.webp');
    expect(avatarImage(40, 181), 'assets/avatar/fat_0_muscle_1.webp');
  });
}
