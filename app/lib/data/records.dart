import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_database.dart';

// Weight is in kg, sleep in minutes.
enum Metric { weight, sleep, steps }

// The value of each metric on each day. Days are written as YYYY-MM-DD.
typedef History = Map<Metric, Map<String, num>>;

final historyProvider = StreamProvider<History>((ref) {
  final db = ref.watch(localDatabaseProvider);
  final query = db.customSelect(
    "SELECT 'weight' AS metric, local_date, weight_kg AS value "
    'FROM measurements WHERE deleted_at IS NULL AND weight_kg IS NOT NULL '
    "UNION ALL SELECT 'sleep', local_date, duration_min "
    'FROM sleep_entries WHERE deleted_at IS NULL '
    "UNION ALL SELECT 'steps', local_date, steps "
    'FROM step_entries WHERE deleted_at IS NULL',
    readsFrom: {db.measurements, db.sleepEntries, db.stepEntries},
  );
  return query.watch().map((rows) {
    final History history = {for (final metric in Metric.values) metric: {}};
    for (final row in rows) {
      final metric = Metric.values.byName(row.read<String>('metric'));
      final day = row.read<String>('local_date');
      history[metric]![day] = row.data['value'] as num;
    }
    return history;
  });
});

// A day has one value of each metric, so saving again corrects it.
Future<void> saveRecord(
  LocalDatabase db,
  Metric metric,
  String day,
  num value,
) {
  final now = Value(DateTime.now().toUtc());
  return db.transaction(() async {
    switch (metric) {
      case Metric.weight:
        final weight = Value(value.toDouble());
        final corrected = await _weightOn(
          db,
          day,
        ).write(MeasurementsCompanion(weightKg: weight, updatedAt: now));
        if (corrected > 0) return;
        await db
            .into(db.measurements)
            .insert(
              MeasurementsCompanion.insert(localDate: day, weightKg: weight),
            );
      case Metric.sleep:
        final minutes = value.toInt();
        final corrected = await _sleepOn(db, day).write(
          SleepEntriesCompanion(durationMin: Value(minutes), updatedAt: now),
        );
        if (corrected > 0) return;
        await db
            .into(db.sleepEntries)
            .insert(
              SleepEntriesCompanion.insert(
                localDate: day,
                durationMin: minutes,
              ),
            );
      case Metric.steps:
        final steps = value.toInt();
        final corrected = await _stepsOn(
          db,
          day,
        ).write(StepEntriesCompanion(steps: Value(steps), updatedAt: now));
        if (corrected > 0) return;
        await db
            .into(db.stepEntries)
            .insert(StepEntriesCompanion.insert(localDate: day, steps: steps));
    }
  });
}

// The row stays in the database, marked as deleted.
Future<void> deleteRecord(LocalDatabase db, Metric metric, String day) async {
  final now = Value(DateTime.now().toUtc());
  switch (metric) {
    case Metric.weight:
      await _weightOn(
        db,
        day,
      ).write(MeasurementsCompanion(deletedAt: now, updatedAt: now));
    case Metric.sleep:
      await _sleepOn(
        db,
        day,
      ).write(SleepEntriesCompanion(deletedAt: now, updatedAt: now));
    case Metric.steps:
      await _stepsOn(
        db,
        day,
      ).write(StepEntriesCompanion(deletedAt: now, updatedAt: now));
  }
}

UpdateStatement<$MeasurementsTable, Measurement> _weightOn(
  LocalDatabase db,
  String day,
) => db.update(db.measurements)
  ..where(
    (t) =>
        t.localDate.equals(day) & t.weightKg.isNotNull() & t.deletedAt.isNull(),
  );

UpdateStatement<$SleepEntriesTable, SleepEntry> _sleepOn(
  LocalDatabase db,
  String day,
) =>
    db.update(db.sleepEntries)
      ..where((t) => t.localDate.equals(day) & t.deletedAt.isNull());

UpdateStatement<$StepEntriesTable, StepEntry> _stepsOn(
  LocalDatabase db,
  String day,
) =>
    db.update(db.stepEntries)
      ..where((t) => t.localDate.equals(day) & t.deletedAt.isNull());

DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

String dayKey(DateTime day) {
  final month = '${day.month}'.padLeft(2, '0');
  return '${day.year}-$month-${'${day.day}'.padLeft(2, '0')}';
}

// The average of the 7 days that end on this day. One or two weights say
// little, so it needs at least 3.
double? weekAverage(Map<String, num> weights, DateTime day) {
  final values = [
    for (var i = 0; i < 7; i++) ?weights[dayKey(addDays(day, -i))],
  ];
  if (values.length < 3) return null;
  return values.reduce((a, b) => a + b) / values.length;
}

// Reads what the person typed. Sleep comes as hours and minutes. Returns null
// when it is not a valid value.
num? parseRecord(Metric metric, List<String> typed) {
  switch (metric) {
    case Metric.weight:
      final kg = double.tryParse(typed[0].trim().replaceFirst(',', '.'));
      if (kg == null || kg < 30 || kg > 300) return null;
      return (kg * 10).round() / 10;
    case Metric.sleep:
      if (typed.every((text) => text.trim().isEmpty)) return null;
      final [hours, minutes] = [
        for (final text in typed)
          text.trim().isEmpty ? 0 : int.tryParse(text.trim()) ?? -1,
      ];
      if (hours < 0 || minutes < 0 || minutes > 59) return null;
      final total = hours * 60 + minutes;
      return total <= 1440 ? total : null;
    case Metric.steps:
      final steps = int.tryParse(typed[0].replaceAll(RegExp(r'[.\s]'), ''));
      return steps != null && steps >= 0 && steps <= 100000 ? steps : null;
  }
}

String formatRecord(Metric metric, num value) {
  switch (metric) {
    case Metric.weight:
      return value.toStringAsFixed(1).replaceFirst('.', ',');
    case Metric.sleep:
      return '${value ~/ 60} h ${'${value.toInt() % 60}'.padLeft(2, '0')}';
    case Metric.steps:
      return '$value'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  }
}
