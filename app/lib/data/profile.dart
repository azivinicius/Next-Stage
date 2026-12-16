import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_database.dart';
import 'records.dart';

// The height in cm, or null while the person has not given it.
final heightProvider = StreamProvider<double?>((ref) {
  final db = ref.watch(localDatabaseProvider);
  return db
      .select(db.profiles)
      .watch()
      .map((rows) => rows.firstOrNull?.heightCm);
});

Future<void> saveHeight(LocalDatabase db, double heightCm) {
  final height = Value(heightCm);
  final now = Value(DateTime.now().toUtc());
  return db.transaction(() async {
    final corrected = await db
        .update(db.profiles)
        .write(ProfilesCompanion(heightCm: height, updatedAt: now));
    if (corrected > 0) return;
    await db
        .into(db.profiles)
        .insert(ProfilesCompanion.insert(heightCm: heightCm));
  });
}

// Accepts centimetres (181) and metres (1,81).
double? parseHeight(String typed) {
  final number = double.tryParse(typed.trim().replaceFirst(',', '.'));
  if (number == null) return null;
  final cm = (number < 3 ? number * 100 : number).roundToDouble();
  return cm >= 100 && cm <= 250 ? cm : null;
}

// The weight that shapes the avatar: the 7-day average or, with few records,
// the last weight up to that day.
double? bodyWeight(Map<String, num> weights, DateTime day) {
  if (weekAverage(weights, day) case final average?) return average;
  final today = dayKey(day);
  final days = weights.keys.where((key) => key.compareTo(today) <= 0).toList()
    ..sort();
  return days.isEmpty ? null : weights[days.last]!.toDouble();
}

// The images come from tool/avatar/render_mannequin.py, with body fat from 0
// to 12 and muscle from 0 to 6. Weight and height alone can't tell fat from
// muscle, so a body mass index of 20 is the leanest image and 33 the fullest.
// Muscle stays at a beginner's level until strength records exist (0.2).
String avatarImage(double weightKg, double heightCm) {
  final metres = heightCm / 100;
  final bodyMassIndex = weightKg / (metres * metres);
  final fat = ((bodyMassIndex - 20) / 13 * 12).round().clamp(0, 12);
  return 'assets/avatar/fat_${fat}_muscle_1.webp';
}
