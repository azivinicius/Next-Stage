import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

part 'local_database.g.dart';

// Columns and rules come from docs/er-diagram.md. The other tables are added
// when a screen first uses them.
mixin SyncedRecord on Table {
  TextColumn get id => text()
      .clientDefault(() => const Uuid().v7())
      .check(const CustomExpression("id GLOB '????????-????-7*'"))();

  DateTimeColumn get createdAt => dateTime().clientDefault(_now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(_now)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

mixin DayRecord on SyncedRecord {
  // The user's day, as YYYY-MM-DD.
  TextColumn get localDate =>
      text().check(const CustomExpression('local_date IS date(local_date)'))();

  DateTimeColumn get recordedAt => dateTime().clientDefault(_now)();
}

DateTime _now() => DateTime.now().toUtc();

@TableIndex.sql('CREATE INDEX measurements_day ON measurements (local_date)')
class Measurements extends Table with SyncedRecord, DayRecord {
  RealColumn get weightKg => real().nullable().check(
    const CustomExpression('weight_kg BETWEEN 30 AND 300'),
  )();
  RealColumn get waistCm => real().nullable().check(
    const CustomExpression('waist_cm BETWEEN 40 AND 200'),
  )();

  @override
  List<String> get customConstraints => [
    'CHECK (weight_kg IS NOT NULL OR waist_cm IS NOT NULL)',
  ];
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX step_entries_day ON step_entries (local_date) '
  'WHERE deleted_at IS NULL',
)
class StepEntries extends Table with SyncedRecord, DayRecord {
  IntColumn get steps =>
      integer().check(const CustomExpression('steps BETWEEN 0 AND 100000'))();
}

@TableIndex.sql(
  'CREATE UNIQUE INDEX sleep_entries_day ON sleep_entries (local_date) '
  'WHERE deleted_at IS NULL',
)
class SleepEntries extends Table with SyncedRecord, DayRecord {
  IntColumn get durationMin => integer().check(
    const CustomExpression('duration_min BETWEEN 0 AND 1440'),
  )();
}

// One row. Birth date and sex join it with the sign-up screen.
class Profiles extends Table with SyncedRecord {
  RealColumn get heightCm =>
      real().check(const CustomExpression('height_cm BETWEEN 100 AND 250'))();
}

@DriftDatabase(tables: [Measurements, StepEntries, SleepEntries, Profiles])
class LocalDatabase extends _$LocalDatabase {
  // Tests pass their own database; the app opens the encrypted file.
  LocalDatabase([QueryExecutor? executor])
    : super(executor ?? LazyDatabase(_openEncrypted));

  @override
  int get schemaVersion => 2;

  // Phones that already have the app keep their data: each new version only
  // adds what is missing. Never change a step that was already installed.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(profiles);
    },
  );
}

Future<QueryExecutor> _openEncrypted() async {
  return driftDatabase(
    name: 'next_stage',
    native: encryptedWith(await _readOrCreateKey()),
  );
}

DriftNativeOptions encryptedWith(String key) {
  return DriftNativeOptions(
    setup: (db) {
      // Plain SQLite ignores PRAGMA key and would save the data unencrypted.
      if (db.select('PRAGMA cipher').isEmpty) {
        throw StateError('SQLite was built without encryption');
      }
      db.execute("PRAGMA key = '$key'");
      // A wrong key only fails on the first read, so read now.
      db.select('SELECT count(*) FROM sqlite_master');
    },
  );
}

// The key is random and lives in the Android Keystore or the iOS Keychain.
Future<String> _readOrCreateKey() async {
  // By default the plugin erases everything after a read error, and losing the
  // key means losing the database.
  const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );

  final saved = await storage.read(key: 'database_key');
  if (saved != null) return saved;

  final random = Random.secure();
  final key = [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  await storage.write(key: 'database_key', value: key);
  return key;
}

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  final db = LocalDatabase();
  ref.onDispose(db.close);
  return db;
});
