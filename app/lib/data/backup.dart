import 'dart:convert';

import 'package:drift/drift.dart';

import 'local_database.dart';

// The backup is plain JSON with every row of every table, so new tables are
// included automatically.
Future<String> createBackup(LocalDatabase db) {
  return db.transaction(() async {
    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in db.allTables) {
      final name = table.actualTableName;
      final rows = await db.customSelect('SELECT * FROM $name').get();
      tables[name] = [for (final row in rows) row.data];
    }
    return jsonEncode({'schema_version': db.schemaVersion, 'tables': tables});
  });
}

// Restores only into an empty app, so it never overwrites a record. If any row
// fails, nothing is restored.
Future<void> restoreBackup(LocalDatabase db, String json) async {
  final backup = jsonDecode(json) as Map<String, dynamic>;
  if ((backup['schema_version'] as int) > db.schemaVersion) {
    throw const FormatException('This backup is from a newer app version');
  }
  final tables = backup['tables'] as Map<String, dynamic>;

  await db.transaction(() async {
    for (final table in db.allTables) {
      final name = table.actualTableName;
      final existing = await db
          .customSelect('SELECT 1 FROM $name LIMIT 1')
          .get();
      if (existing.isNotEmpty) throw StateError('$name is not empty');

      for (final row in tables[name] as List<dynamic>? ?? const []) {
        final values = row as Map<String, dynamic>;
        final columns = table.columnsByName.keys
            .where(values.containsKey)
            .toList();
        final marks = List.filled(columns.length, '?').join(', ');
        await db.customInsert(
          'INSERT INTO $name (${columns.join(', ')}) VALUES ($marks)',
          variables: [
            for (final column in columns)
              Variable<Object>(values[column] as Object?),
          ],
          updates: {table},
        );
      }
    }
  });
}
