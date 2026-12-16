import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:next_stage/data/local_database.dart';

void main() {
  test('banco local abre e responde', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    final row = await db.customSelect('SELECT sqlite_version() AS v').getSingle();
    expect(row.read<String>('v'), isNotEmpty);
    await db.close();
  });
}
