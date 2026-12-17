import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/workouts.dart';
import '../theme.dart';
import 'brand_title.dart';
import 'choice_bar.dart';
import 'draggable_card.dart';
import 'session_types.dart';
import 'workout_screen.dart';
import 'workout_sheets.dart';

// What the list of each type says.
const _texts = {
  SessionType.strength: (
    empty: 'Nenhuma ficha ainda',
    hint: 'Comece com seis fichas prontas e mude o que quiser.',
    starter: 'Adicionar fichas A–F',
    add: 'Nova ficha',
  ),
  SessionType.cardio: (
    empty: 'Nenhum cardio ainda',
    hint: 'Comece com três exemplos e mude o que quiser.',
    starter: 'Adicionar exemplos',
    add: 'Novo cardio',
  ),
  SessionType.core: (
    empty: 'Nenhum abdominal ainda',
    hint: 'Comece com dois exemplos e mude o que quiser.',
    starter: 'Adicionar exemplos',
    add: 'Novo abdominal',
  ),
};

class WorkoutsScreen extends ConsumerStatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  ConsumerState<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends ConsumerState<WorkoutsScreen> {
  SessionType _type = SessionType.strength;

  // The order right after a drag, until the database confirms it.
  List<Training>? _reordered;

  Future<void> _add() async {
    final name = await askWorkoutName(context, _type);
    if (name == null || !mounted) return;
    final id = await addWorkout(ref.read(localDatabaseProvider), _type, name);
    if (mounted) _open(id);
  }

  void _open(String id) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => WorkoutScreen(id)),
    );
  }

  void _reorder(List<Training> trainings, int from, int to) {
    final moved = [...trainings];
    moved.insert(to, moved.removeAt(from));
    setState(() => _reordered = moved);
    reorderWorkouts(ref.read(localDatabaseProvider), [
      for (final training in moved) training.workout.id,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(workoutsProvider, (_, _) => _reordered = null);
    final saved = ref.watch(workoutsProvider);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 92,
        titleSpacing: 24,
        title: const BrandTitle(title: 'Treinos'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: ChoiceBar(
              options: {
                for (final type in SessionType.values) type: type.label,
              },
              selected: _type,
              color: _type.color,
              onChanged: (type) => setState(() {
                _type = type;
                _reordered = null;
              }),
            ),
          ),
          Expanded(
            child: switch (saved) {
              AsyncValue(:final value?) => _content([
                for (final training in value)
                  if (training.workout.sessionType == _type) training,
              ]),
              AsyncValue(hasError: true) => const Center(
                child: Text('Não foi possível abrir seus treinos.'),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }

  Widget _content(List<Training> trainings) =>
      trainings.isEmpty ? _empty() : _list(_reordered ?? trainings);

  Widget _empty() {
    final texts = _texts[_type]!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                texts.empty,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                texts.hint,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: AppColors.muted),
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _type.color),
                onPressed: () =>
                    addStarterWorkouts(ref.read(localDatabaseProvider), _type),
                child: Text(texts.starter),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: outlinedIn(_type.color),
                onPressed: _add,
                child: const Text('Criar do zero'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _list(List<Training> trainings) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      buildDefaultDragHandles: false,
      proxyDecorator: draggedCard,
      onReorderItem: (from, to) => _reorder(trainings, from, to),
      itemCount: trainings.length,
      itemBuilder: (_, index) {
        final workout = trainings[index].workout;
        return DraggableCard(
          key: ValueKey(workout.id),
          index: index,
          onTap: () => _open(workout.id),
          child: Row(
            children: [
              if (_type == SessionType.strength)
                SizedBox(
                  width: 46,
                  child: Text(
                    workoutLetter(index),
                    style: numberStyle(44).copyWith(color: _type.color),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workout.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      workoutSummary(trainings[index]),
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      footer: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: OutlinedButton.icon(
          style: outlinedIn(_type.color),
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: Text(_texts[_type]!.add),
        ),
      ),
    );
  }
}
