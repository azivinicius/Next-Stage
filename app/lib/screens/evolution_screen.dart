import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/profile.dart';
import '../data/records.dart';
import '../theme.dart';
import 'avatar.dart';

// The body at the first weight, next to the body in the chosen week.
class EvolutionScreen extends ConsumerStatefulWidget {
  const EvolutionScreen({super.key});

  @override
  ConsumerState<EvolutionScreen> createState() => _EvolutionScreenState();
}

class _EvolutionScreenState extends ConsumerState<EvolutionScreen> {
  // Null means today.
  int? _week;

  @override
  Widget build(BuildContext context) {
    final weights = ref.watch(historyProvider).value?[Metric.weight] ?? {};
    final height = ref.watch(heightProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sua evolução',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
        ),
      ),
      body: weights.isEmpty || height == null
          ? const SizedBox.shrink()
          : _comparison(weights, height),
    );
  }

  Widget _comparison(Map<String, num> weights, double height) {
    final days = weights.keys.toList()..sort();
    final first = DateTime.parse(days.first);
    final today = addDays(DateTime.now(), 0);
    // Rounded because a day can have 23 or 25 hours.
    final weeks = (today.difference(first).inHours / 24).round() ~/ 7;
    final week = _week ?? weeks;
    final day = week == weeks ? today : addDays(first, 7 * week);
    final before = weights[days.first]!.toDouble();
    final now = bodyWeight(weights, day)!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _panel(
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Opacity(
                opacity: 0.6,
                child: _body('Início', AppColors.white, before, height),
              ),
              _body(
                week == weeks ? 'Hoje' : 'Semana $week',
                AppColors.green,
                now,
                height,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (weeks == 0)
          const Text(
            'Depois de uma semana de registros, você vai poder arrastar uma '
            'barra aqui e ver cada semana.',
            style: TextStyle(fontSize: 15, color: AppColors.muted),
          )
        else ...[
          const Text(
            'Arraste para ver cada semana',
            style: TextStyle(fontSize: 15, color: AppColors.muted),
          ),
          Slider(
            value: week.toDouble(),
            max: weeks.toDouble(),
            divisions: weeks,
            semanticFormatterCallback: (value) => 'Semana ${value.round()}',
            onChanged: (value) => setState(() => _week = value.round()),
          ),
        ],
        const SizedBox(height: 8),
        _panel(
          Column(
            children: [
              _row(
                'Peso no início',
                '${formatRecord(Metric.weight, before)} kg',
              ),
              _row('Peso médio', '${formatRecord(Metric.weight, now)} kg'),
              _row(
                'Altura',
                '${height.round()} cm',
                onTap: () => askHeight(context, ref, height),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'O corpo acompanha sua média de peso. É uma estimativa: ainda não '
          'separa gordura de músculo.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
      ],
    );
  }

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );

  Widget _body(String name, Color color, double weight, double height) =>
      Column(
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Avatar(weightKg: weight, heightCm: height, size: 300),
        ],
      );

  Widget _row(String name, String value, {VoidCallback? onTap}) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontSize: 16, color: AppColors.muted),
            ),
          ),
          Text(value, style: numberStyle(26)),
          if (onTap != null)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.edit, size: 18, color: AppColors.green),
            ),
        ],
      ),
    ),
  );
}
