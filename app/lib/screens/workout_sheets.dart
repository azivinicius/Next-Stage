import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/workouts.dart';
import '../theme.dart';
import 'choice_bar.dart';
import 'session_types.dart';

// What the person chose: the new values, or null to delete the exercise.
typedef ExerciseChoice = ({ExerciseForm? form});

// Returns null when the sheet is closed without saving.
Future<String?> askWorkoutName(
  BuildContext context,
  SessionType type, {
  String? current,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _WorkoutNameSheet(type, current),
);

Future<ExerciseChoice?> askExercise(
  BuildContext context,
  SessionType type, {
  WorkoutExercise? current,
}) => showModalBottomSheet<ExerciseChoice>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _ExerciseSheet(type, current),
);

class _WorkoutNameSheet extends StatefulWidget {
  const _WorkoutNameSheet(this.type, this.current);

  final SessionType type;
  final String? current;

  @override
  State<_WorkoutNameSheet> createState() => _WorkoutNameSheetState();
}

class _WorkoutNameSheetState extends State<_WorkoutNameSheet> {
  late final _name = TextEditingController(text: widget.current);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Digite o nome.');
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      title: widget.current != null
          ? 'Renomear'
          : switch (widget.type) {
              SessionType.strength => 'Nova ficha',
              SessionType.cardio => 'Novo cardio',
              SessionType.core => 'Novo abdominal',
            },
      color: widget.type.color,
      error: _error,
      onSave: _save,
      fields: [
        _field(
          'Nome',
          _name,
          hint: switch (widget.type) {
            SessionType.strength => 'Ex.: Peito e tríceps',
            SessionType.cardio => 'Ex.: Corrida longa',
            SessionType.core => 'Ex.: Abdominal rápido',
          },
          autofocus: true,
          onDone: _save,
        ),
      ],
    );
  }
}

// What an exercise counts. The name is the label of its field.
enum _Unit {
  reps('reps'),
  seconds('s'),
  minutes('min'),
  metres('m'),
  kilometres('km');

  const _Unit(this.label);

  final String label;
}

const _units = {
  SessionType.strength: [_Unit.reps],
  SessionType.cardio: [
    _Unit.minutes,
    _Unit.seconds,
    _Unit.kilometres,
    _Unit.metres,
  ],
  SessionType.core: [_Unit.reps, _Unit.seconds, _Unit.minutes],
};

class _ExerciseSheet extends StatefulWidget {
  const _ExerciseSheet(this.type, this.current);

  final SessionType type;
  final WorkoutExercise? current;

  @override
  State<_ExerciseSheet> createState() => _ExerciseSheetState();
}

class _ExerciseSheetState extends State<_ExerciseSheet> {
  late _Unit _unit;
  late final TextEditingController _name, _sets, _repsMin, _repsMax, _amount;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    final seconds = current?.durationSec;
    final metres = current?.distanceM;
    _unit = seconds != null
        ? (seconds % 60 == 0 ? _Unit.minutes : _Unit.seconds)
        : metres != null
        ? (metres < 1000 ? _Unit.metres : _Unit.kilometres)
        : current?.repsMin != null
        ? _Unit.reps
        : _units[widget.type]!.first;
    // formatDuration and formatDistance end with the unit, such as 2,5 km.
    final amount = seconds != null
        ? formatDuration(seconds)
        : metres != null
        ? formatDistance(metres)
        : '';

    _name = TextEditingController(text: current?.exerciseName);
    _sets = TextEditingController(text: current?.sets?.toString());
    _repsMin = TextEditingController(text: current?.repsMin?.toString());
    _repsMax = TextEditingController(text: current?.repsMax?.toString());
    _amount = TextEditingController(text: amount.split(' ').first);
  }

  @override
  void dispose() {
    for (final field in [_name, _sets, _repsMin, _repsMax, _amount]) {
      field.dispose();
    }
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final sets = _read(_sets);
    final isReps = _unit == _Unit.reps;
    final from = isReps ? _read(_repsMin) : null;
    final to = isReps ? _read(_repsMax) : null;
    // With only one of the two filled in, it is a single number of reps.
    final repsMin = from ?? to;
    final repsMax = to ?? from;
    final durationSec = switch (_unit) {
      _Unit.seconds => _read(_amount),
      _Unit.minutes => _read(_amount, times: 60),
      _ => null,
    };
    final distanceM = switch (_unit) {
      _Unit.metres => _read(_amount),
      _Unit.kilometres => _read(_amount, times: 1000),
      _ => null,
    };

    final error = name.isEmpty
        ? 'Digite o nome.'
        : sets != null && (sets < 1 || sets > 20)
        ? (widget.type == SessionType.cardio
              ? 'As vezes vão de 1 a 20.'
              : 'As séries vão de 1 a 20.')
        : repsMin != null && (repsMin < 1 || repsMax! > 100)
        ? 'As repetições vão de 1 a 100.'
        : repsMin != null && repsMin > repsMax!
        ? 'A primeira repetição deve ser a menor.'
        : durationSec != null && (durationSec < 1 || durationSec > 36000)
        ? 'O tempo vai de 1 segundo a 10 horas.'
        : distanceM != null && (distanceM < 1 || distanceM > 100000)
        ? 'A distância vai de 1 metro a 100 km.'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final form = (
      name: name,
      sets: sets,
      repsMin: repsMin,
      repsMax: repsMax,
      durationSec: durationSec,
      distanceM: distanceM,
    );
    Navigator.pop<ExerciseChoice>(context, (form: form));
  }

  // Null when it is empty. Anything that is not a number becomes 0, which is
  // never accepted.
  int? _read(TextEditingController field, {int times = 1}) {
    final text = field.text.trim().replaceFirst(',', '.');
    if (text.isEmpty) return null;
    final number = double.tryParse(text);
    return number == null || !number.isFinite ? 0 : (number * times).round();
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.current == null;
    final isCardio = widget.type == SessionType.cardio;
    final units = _units[widget.type]!;
    return _Sheet(
      title: isCardio
          ? (isNew ? 'Nova etapa' : 'Etapa')
          : (isNew ? 'Novo exercício' : 'Exercício'),
      color: widget.type.color,
      error: _error,
      onSave: _save,
      deleteLabel: isCardio ? 'Excluir etapa' : 'Excluir exercício',
      onDelete: isNew
          ? null
          : () => Navigator.pop<ExerciseChoice>(context, (form: null)),
      fields: [
        _field(
          'Nome',
          _name,
          hint: switch (widget.type) {
            SessionType.strength => 'Ex.: Supino reto com barra',
            SessionType.cardio => 'Ex.: Correr forte',
            SessionType.core => 'Ex.: Prancha',
          },
          autofocus: isNew,
        ),
        if (units.length > 1) ...[
          const SizedBox(height: 14),
          ChoiceBar(
            options: {for (final unit in units) unit: unit.label},
            selected: _unit,
            color: widget.type.color,
            onChanged: (unit) => setState(() {
              _unit = unit;
              _error = null;
            }),
          ),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _field(
                isCardio ? 'Vezes' : 'Séries',
                _sets,
                isNumber: true,
              ),
            ),
            const SizedBox(width: 12),
            if (_unit == _Unit.reps) ...[
              Expanded(child: _field('Reps de', _repsMin, isNumber: true)),
              const SizedBox(width: 12),
              Expanded(
                child: _field('até', _repsMax, isNumber: true, onDone: _save),
              ),
            ] else
              Expanded(
                flex: 2,
                child: _field(
                  switch (_unit) {
                    _Unit.seconds => 'Segundos',
                    _Unit.minutes => 'Minutos',
                    _Unit.metres => 'Metros',
                    _ => 'Quilômetros',
                  },
                  _amount,
                  isNumber: true,
                  onDone: _save,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

// The field with onDone is the last one: the keyboard's button saves.
Widget _field(
  String label,
  TextEditingController controller, {
  String? hint,
  bool autofocus = false,
  bool isNumber = false,
  VoidCallback? onDone,
}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: 1.5),
  );
  return TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: isNumber
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: onDone == null
        ? TextInputAction.next
        : TextInputAction.done,
    onSubmitted: onDone == null ? null : (_) => onDone(),
    style: isNumber ? numberStyle(34) : const TextStyle(fontSize: 19),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.disabled),
      labelStyle: const TextStyle(fontSize: 18, color: AppColors.muted),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      enabledBorder: border(AppColors.muted),
      focusedBorder: border(AppColors.green),
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.color,
    required this.fields,
    required this.error,
    required this.onSave,
    this.deleteLabel = '',
    this.onDelete,
  });

  final String title;
  final Color color;
  final List<Widget> fields;
  final String? error;
  final VoidCallback onSave;
  final String deleteLabel;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        // Keeps the sheet above the keyboard.
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...fields,
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                error ?? '',
                style: const TextStyle(fontSize: 15, color: AppColors.orange),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: onSave,
              child: const Text('Salvar'),
            ),
            if (onDelete != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.orange,
                  minimumSize: const Size(64, 52),
                ),
                onPressed: onDelete,
                child: Text(deleteLabel),
              ),
          ],
        ),
      ),
    );
  }
}
