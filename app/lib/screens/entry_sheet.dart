import 'package:material_ui/material_ui.dart';

import '../data/records.dart';
import '../theme.dart';

// What the person chose: a new value, or null to delete the record. The sheet
// itself returns null when it is closed without choosing.
typedef EntryChoice = ({num? value});

const _titles = {
  Metric.weight: 'Peso',
  Metric.sleep: 'Sono',
  Metric.steps: 'Passos',
};

const _errors = {
  Metric.weight: 'Digite um peso entre 30 e 300 kg.',
  Metric.sleep: 'Digite até 24 horas, com minutos de 0 a 59.',
  Metric.steps: 'Digite um número entre 0 e 100.000.',
};

class EntrySheet extends StatefulWidget {
  const EntrySheet({
    super.key,
    required this.metric,
    required this.day,
    required this.current,
  });

  final Metric metric;
  final String day;
  final num? current;

  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  late final List<TextEditingController> _fields;
  String? _error;

  @override
  void initState() {
    super.initState();
    final value = widget.current;
    final texts = switch (widget.metric) {
      Metric.sleep => [
        value == null ? '' : '${value ~/ 60}',
        value == null ? '' : '${value.toInt() % 60}',
      ],
      Metric.weight => [
        value == null ? '' : formatRecord(Metric.weight, value),
      ],
      Metric.steps => [value == null ? '' : '$value'],
    };
    _fields = [for (final text in texts) TextEditingController(text: text)];
    _fields.first.selection = TextSelection(
      baseOffset: 0,
      extentOffset: texts.first.length,
    );
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  void _save() {
    final value = parseRecord(widget.metric, [
      for (final field in _fields) field.text,
    ]);
    if (value == null) {
      setState(() => _error = _errors[widget.metric]);
      return;
    }
    Navigator.pop<EntryChoice>(context, (value: value));
  }

  @override
  Widget build(BuildContext context) {
    final labels = switch (widget.metric) {
      Metric.weight => ['Quilos'],
      Metric.sleep => ['Horas', 'Minutos'],
      Metric.steps => ['Passos'],
    };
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _titles[widget.metric]!,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        widget.day,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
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
            Row(
              children: [
                for (final (i, field) in _fields.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: field,
                      autofocus: i == 0,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: widget.metric == Metric.weight,
                      ),
                      textInputAction: i == _fields.length - 1
                          ? TextInputAction.done
                          : TextInputAction.next,
                      onSubmitted: i == _fields.length - 1
                          ? (_) => _save()
                          : null,
                      style: numberStyle(48),
                      decoration: InputDecoration(
                        labelText: labels[i],
                        labelStyle: const TextStyle(
                          fontSize: 18,
                          color: AppColors.muted,
                        ),
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.muted),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.green,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                _error ?? '',
                style: const TextStyle(fontSize: 15, color: AppColors.orange),
              ),
            ),
            FilledButton(onPressed: _save, child: const Text('Salvar')),
            if (widget.current != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.orange,
                  minimumSize: const Size(64, 52),
                ),
                onPressed: () =>
                    Navigator.pop<EntryChoice>(context, (value: null)),
                child: const Text('Excluir registro'),
              ),
          ],
        ),
      ),
    );
  }
}
