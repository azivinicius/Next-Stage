import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/week.dart';
import '../data/workouts.dart';
import '../theme.dart';
import 'brand_title.dart';
import 'session_types.dart';
import 'slot_sheet.dart';

const _trayHeight = 48.0;
const _rowsTop = _trayHeight + 8;
const _labelWidth = 46.0;
const _gap = 6.0;

// The week as a board. Every change is saved right away and can be undone.
class WeekScreen extends ConsumerStatefulWidget {
  const WeekScreen({super.key});

  @override
  ConsumerState<WeekScreen> createState() => _WeekScreenState();
}

class _WeekScreenState extends ConsumerState<WeekScreen> {
  final _board = GlobalKey();
  final _random = Random();

  // The block being dragged and where its centre is on the board.
  ({PlanSlot slot, bool isNew, Offset centre})? _drag;

  WeekHistory get _history => ref.read(weekHistoryProvider.notifier);

  // The block floats a little above the finger, so it stays visible.
  Offset _centre(Offset finger) =>
      (_board.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        finger,
      ) -
      const Offset(0, 14);

  void _startDrag(PlanSlot slot, Offset finger, {required bool isNew}) {
    HapticFeedback.selectionClick();
    setState(() => _drag = (slot: slot, isNew: isNew, centre: _centre(finger)));
  }

  void _moveDrag(Offset finger) {
    final drag = _drag;
    if (drag == null) return;
    setState(
      () =>
          _drag = (slot: drag.slot, isNew: drag.isNew, centre: _centre(finger)),
    );
  }

  void _drop(List<PlanSlot> week, double blockWidth, double rowHeight) {
    final drag = _drag;
    setState(() => _drag = null);
    if (drag == null) return;

    final (:slot, :isNew, :centre) = drag;
    if (centre.dy < _trayHeight) {
      if (!isNew) _history.change([...week]..remove(slot));
      return;
    }
    final weekday = _weekdayAt(centre, rowHeight);
    if (weekday == null || !isNew && weekday == slot.weekday) return;
    final index = (centre.dx - _labelWidth) ~/ (blockWidth + _gap);
    final changed = placeSlot(
      week,
      slot,
      weekday,
      onto: _ofDay(week, weekday).elementAtOrNull(max(0, index)),
    );
    if (changed == null) {
      _say('Cabem $maxPerDay treinos por dia.');
      return;
    }
    HapticFeedback.lightImpact();
    _history.change(changed);
  }

  int? _weekdayAt(Offset centre, double rowHeight) {
    final weekday = ((centre.dy - _rowsTop) / rowHeight).floor() + 1;
    return weekday >= 1 && weekday <= 7 ? weekday : null;
  }

  List<PlanSlot> _ofDay(List<PlanSlot> week, int weekday) =>
      week.where((slot) => slot.weekday == weekday).toList()..sort(
        (a, b) =>
            a.minute != b.minute ? a.minute - b.minute : a.id.compareTo(b.id),
      );

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  // The first training of this type that is not in the week yet.
  PlanSlot? _fresh(
    SessionType type,
    List<PlanSlot> week,
    List<Training> trainings,
  ) {
    final options = trainings.where((t) => t.workout.sessionType == type);
    if (options.isEmpty) return null;
    final used = {for (final slot in week) slot.workoutId};
    return newSlot(
      options.firstWhere(
        (t) => !used.contains(t.workout.id),
        orElse: () => options.first,
      ),
      1,
    );
  }

  // A tap on the tray adds to the emptiest day.
  void _addTo(List<PlanSlot> week, PlanSlot slot) {
    var weekday = 1;
    for (var day = 2; day <= 7; day++) {
      if (_ofDay(week, day).length < _ofDay(week, weekday).length) {
        weekday = day;
      }
    }
    final changed = placeSlot(week, slot, weekday);
    changed == null ? _say('A semana está cheia.') : _history.change(changed);
  }

  @override
  Widget build(BuildContext context) {
    final trainings = ref.watch(workoutsProvider).value;
    final isLoaded = trainings != null && ref.watch(weekProvider).hasValue;
    final week = ref.watch(boardProvider);
    final canUndo = ref.watch(weekHistoryProvider).length > 1;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 112,
        titleSpacing: 24,
        title: const BrandTitle(
          title: 'Semana',
          subtitle: 'Arraste os treinos e monte a sua semana.',
        ),
        actions: [
          IconButton(
            tooltip: 'Desfazer',
            onPressed: canUndo ? _history.undo : null,
            icon: const Icon(Icons.undo),
          ),
        ],
      ),
      body: !isLoaded
          ? const SizedBox.shrink()
          : LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: _content(week, trainings, constraints),
              ),
            ),
    );
  }

  Widget _content(
    List<PlanSlot> week,
    List<Training> trainings,
    BoxConstraints constraints,
  ) {
    final clashes = findClashes(week, trainings);
    // The seven days share the height left by the tray and the buttons. With
    // one pixel to spare nothing scrolls, and the finger only moves blocks.
    final rowHeight = ((constraints.maxHeight - _rowsTop - 133) / 7).clamp(
      46.0,
      68.0,
    );
    final blockWidth =
        (constraints.maxWidth - 8 - _labelWidth - 8 - _gap * 2) / maxPerDay;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            key: _board,
            height: _rowsTop + rowHeight * 7,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 8,
                  right: 8,
                  height: _trayHeight,
                  child: _drag != null && !_drag!.isNew
                      ? _bin()
                      : _tray(week, trainings, blockWidth, rowHeight),
                ),
                for (var day = 1; day <= 7; day++)
                  _dayRow(day, rowHeight, clashes),
                ..._blocks(week, trainings, clashes, blockWidth, rowHeight),
              ],
            ),
          ),
          SizedBox(height: 56, child: _status(week, trainings, clashes)),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
            child: _shuffleButton(week, trainings),
          ),
        ],
      ),
    );
  }

  Widget _tray(
    List<PlanSlot> week,
    List<Training> trainings,
    double blockWidth,
    double rowHeight,
  ) {
    return Row(
      spacing: 8,
      children: [
        for (final type in const [
          SessionType.cardio,
          SessionType.strength,
          SessionType.core,
        ])
          Expanded(
            child: GestureDetector(
              onTap: () {
                final slot = _fresh(type, week, trainings);
                slot == null ? _explainEmpty(type) : _addTo(week, slot);
              },
              onPanStart: (details) {
                final slot = _fresh(type, week, trainings);
                if (slot == null) {
                  _explainEmpty(type);
                  return;
                }
                _startDrag(slot, details.globalPosition, isNew: true);
              },
              onPanUpdate: (details) => _moveDrag(details.globalPosition),
              onPanEnd: (_) => _drop(week, blockWidth, rowHeight),
              onPanCancel: () => setState(() => _drag = null),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: type.color, width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '+ ${type.label}',
                  maxLines: 1,
                  semanticsLabel: 'Adicionar ${type.label}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: type.color,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _explainEmpty(SessionType type) =>
      _say('Crie um treino de ${type.label} na aba Treinos.');

  Widget _bin() {
    final isOver = _drag!.centre.dy < _trayHeight;
    final color = isOver ? AppColors.background : AppColors.muted;
    return Container(
      decoration: BoxDecoration(
        color: isOver ? AppColors.pink : AppColors.raised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          Icon(Icons.delete_outline, color: color),
          Text(
            'Solte aqui para tirar',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayRow(int day, double rowHeight, List<Clash> clashes) {
    final isTarget =
        _drag != null && _weekdayAt(_drag!.centre, rowHeight) == day;
    final hasClash = clashes.any(
      (c) => c.first.weekday == day || c.second.weekday == day,
    );
    return Positioned(
      left: 0,
      right: 0,
      top: _rowsTop + (day - 1) * rowHeight,
      height: rowHeight,
      child: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 10),
        decoration: BoxDecoration(
          color: isTarget ? AppColors.raised : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          weekdayNames[day - 1],
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: hasClash
                ? AppColors.pink
                : day == DateTime.now().weekday
                ? AppColors.white
                : AppColors.muted,
          ),
        ),
      ),
    );
  }

  List<Widget> _blocks(
    List<PlanSlot> week,
    List<Training> trainings,
    List<Clash> clashes,
    double blockWidth,
    double rowHeight,
  ) {
    final blockHeight = rowHeight - 8;
    final byId = {for (final t in trainings) t.workout.id: t};
    final strength = [
      for (final t in trainings)
        if (t.workout.sessionType == SessionType.strength) t.workout.id,
    ];
    final fighting = {
      for (final clash in clashes) ...[clash.first.id, clash.second.id],
    };

    Widget block(PlanSlot slot, Offset position, {bool isDragged = false}) {
      final workout = byId[slot.workoutId]!.workout;
      final letter = strength.indexOf(workout.id);
      return AnimatedPositioned(
        key: ValueKey(slot.id),
        duration: Duration(milliseconds: isDragged ? 0 : 260),
        curve: Curves.easeOut,
        left: position.dx,
        top: position.dy,
        width: blockWidth,
        height: blockHeight,
        child: GestureDetector(
          onTap: () => showSlotSheet(context, slot.id),
          onPanStart: (details) =>
              _startDrag(slot, details.globalPosition, isNew: false),
          onPanUpdate: (details) => _moveDrag(details.globalPosition),
          onPanEnd: (_) => _drop(week, blockWidth, rowHeight),
          onPanCancel: () => setState(() => _drag = null),
          child: _Block(
            // "A · Peito" fits where "Peito, ombro e tríceps" does not.
            name: letter < 0
                ? workout.name
                : '${workoutLetter(letter)} · '
                      '${workout.name.split(RegExp(r'[,\s]')).first}',
            label:
                '${workout.name}, ${weekdayNames[slot.weekday - 1]}, '
                '${formatMinute(slot.minute)}',
            time: formatMinute(slot.minute),
            color: workout.sessionType.color,
            isDragged: isDragged,
            isFighting: fighting.contains(slot.id),
          ),
        ),
      );
    }

    final drag = _drag;
    return [
      for (var day = 1; day <= 7; day++)
        for (final (i, slot) in _ofDay(week, day).indexed)
          if (slot.id != drag?.slot.id)
            block(
              slot,
              Offset(
                _labelWidth + i * (blockWidth + _gap),
                _rowsTop + (day - 1) * rowHeight + 4,
              ),
            ),
      // Last, so it is drawn over the others.
      if (drag != null)
        block(
          drag.slot,
          drag.centre - Offset(blockWidth / 2, blockHeight / 2),
          isDragged: true,
        ),
    ];
  }

  Widget _status(
    List<PlanSlot> week,
    List<Training> trainings,
    List<Clash> clashes,
  ) {
    final clash = clashes.firstOrNull;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              clash?.text ??
                  (week.isEmpty
                      ? 'Toque em Sortear para ganhar uma semana pronta.'
                      : 'Tudo combina!'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: clash == null ? AppColors.white : AppColors.pink,
              ),
            ),
          ),
          if (clash != null) ...[
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.pink,
                minimumSize: const Size(64, 48),
              ),
              onPressed: () {
                final solved = solveClash(week, trainings, clash);
                identical(solved, week)
                    ? _say('Não achei um dia melhor. Tire um dos dois.')
                    : _history.change(solved);
              },
              child: const Text('Resolver'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _shuffleButton(List<PlanSlot> week, List<Training> trainings) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.raised,
          foregroundColor: AppColors.white,
        ),
        onPressed: trainings.isEmpty
            ? null
            : () => _history.change(
                week.isEmpty
                    ? suggestWeek(trainings, _random)
                    : shuffleWeek(week, trainings, _random),
              ),
        icon: const Icon(Icons.casino_outlined),
        label: const Text('Sortear'),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.name,
    required this.label,
    required this.time,
    required this.color,
    required this.isDragged,
    required this.isFighting,
  });

  final String name;
  final String label;
  final String time;
  final Color color;
  final bool isDragged;
  final bool isFighting;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: isFighting ? '$label, em conflito' : label,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: isDragged ? 1.1 : 1,
        duration: const Duration(milliseconds: 120),
        // Shakes for a moment each time a clash appears.
        child: TweenAnimationBuilder<double>(
          key: ValueKey(isFighting),
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: isFighting && !still ? 900 : 0),
          builder: (_, progress, child) => Transform.rotate(
            angle: isDragged
                ? -0.05
                : isFighting
                ? sin(progress * 8 * pi) * (1 - progress) * 0.09
                : 0,
            child: child,
          ),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(13),
              border: isFighting
                  ? Border.all(
                      color: AppColors.pink,
                      width: 3,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    )
                  : null,
              boxShadow: isDragged
                  ? const [BoxShadow(color: Colors.black87, blurRadius: 18)]
                  : null,
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.background,
                    ),
                  ),
                  Text(
                    time,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.15,
                      color: AppColors.background,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
