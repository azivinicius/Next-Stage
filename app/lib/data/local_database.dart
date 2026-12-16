import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'local_database.g.dart';

@DriftDatabase(tables: [])
class LocalDatabase extends _$LocalDatabase {
  // Tests pass an in-memory database; the app opens the file on the device.
  LocalDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'next_stage'));

  @override
  int get schemaVersion => 1;
}

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  final db = LocalDatabase();
  ref.onDispose(db.close);
  return db;
});
