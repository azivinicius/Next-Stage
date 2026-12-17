import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/week.dart';
import '../data/workouts.dart';
import '../theme.dart';
import 'choice_bar.dart';
import 'session_types.dart';

Future<void> showSlotSheet(BuildContext context, String slotId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SlotSheet(slotId),
    );

// Changes one block of the board: the training, the day and the time. Each
// change shows on the board right away and can be undone there.
class _SlotSheet extends ConsumerWidget {
  const _SlotSheet(this.slotId);

  final String slotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(boardProvider);
    final trainings = ref.watch(workoutsProvider).value ?? const <Training>[];
    final slot = week.where((s) => s.id == slotId).firstOrNull;
    // It is closing after "Tirar da semana".
    if (slot == null) return const SizedBox.shrink();

    final type = trainings
        .firstWhere((t) => t.workout.id == slot.workoutId)
        .workout
        .sessionType;
    final history = ref.read(weekHistoryProvider.notifier);

    void replace({String? workoutId, int? weekday, int? minute}) {
      history.change([
        for (final s in week)
          if (s.id == slotId)
            (
              id: s.id,
              workoutId: workoutId ?? s.workoutId,
              weekday: weekday ?? s.weekday,
              minute: minute ?? s.minute,
            )
          else
            s,
      ]);
    }

    final fullDays = {
      for (var day = 1; day <= 7; day++)
        if (day != slot.weekday &&
            week.where((s) => s.weekday == day).length >= maxPerDay)
          day,
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final training in trainings)
                  if (training.workout.sessionType == type)
                    _option(
                      training.workout.name,
                      type.color,
                      isSelected: training.workout.id == slot.workoutId,
                      onTap: () => replace(workoutId: training.workout.id),
                    ),
              ],
            ),
            const SizedBox(height: 18),
            ChoiceBar(
              options: {
                for (var day = 1; day <= 7; day++)
                  if (!fullDays.contains(day)) day: weekdayNames[day - 1],
              },
              selected: slot.weekday,
              color: AppColors.white,
              onChanged: (day) => replace(weekday: day),
            ),
            if (fullDays.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Dias com $maxPerDay treinos não aparecem.',
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Horário',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                OutlinedButton(
                  style: outlinedIn(type.color),
                  onPressed: () async {
                    final minute = await _askTime(context, slot.minute);
                    if (minute != null) replace(minute: minute);
                  },
                  child: Text(
                    formatMinute(slot.minute),
                    style: numberStyle(32),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.white),
              onPressed: () => Navigator.pop(context),
              child: const Text('Pronto'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.pink,
                minimumSize: const Size(64, 52),
              ),
              onPressed: () {
                Navigator.pop(context);
                history.change([
                  for (final s in week)
                    if (s.id != slotId) s,
                ]);
              },
              child: const Text('Tirar da semana'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(
    String name,
    Color color, {
    required bool isSelected,
    required VoidCallback onTap,
  }) => Semantics(
    selected: isSelected,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: isSelected ? color : AppColors.card,
        foregroundColor: isSelected ? AppColors.background : AppColors.white,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      onPressed: onTap,
      child: Text(name),
    ),
  );

  Future<int?> _askTime(BuildContext context, int minute) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      helpText: 'Horário do treino',
      cancelText: 'Cancelar',
      confirmText: 'OK',
      hourLabelText: 'Hora',
      minuteLabelText: 'Minuto',
      errorInvalidText: 'Digite um horário válido',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    return time == null ? null : time.hour * 60 + time.minute;
  }
}
