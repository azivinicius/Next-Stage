import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/profile.dart';
import '../data/records.dart';
import '../theme.dart';
import 'avatar.dart';
import 'backup_menu.dart';
import 'entry_sheet.dart';
import 'evolution_screen.dart';

const _weekdays = [
  'segunda-feira',
  'terça-feira',
  'quarta-feira',
  'quinta-feira',
  'sexta-feira',
  'sábado',
  'domingo',
];
const _months = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

String _fullDate(DateTime day) =>
    '${_weekdays[day.weekday - 1]}, ${day.day} de ${_months[day.month - 1]}';

DateTime _currentDay() => addDays(DateTime.now(), 0);

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  DateTime _today = _currentDay();
  late DateTime _day = _today;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Android can keep the app open overnight: go to the new day.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        final now = _currentDay();
        if (now != _today) setState(() => _day = _today = now);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _goTo(DateTime day) {
    setState(() => _day = day.isAfter(_today) ? _today : day);
  }

  Future<void> _edit(Metric metric, num? current) async {
    final day = dayKey(_day);
    final choice = await showModalBottomSheet<EntryChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          EntrySheet(metric: metric, day: _fullDate(_day), current: current),
    );
    if (choice == null) return;

    final db = ref.read(localDatabaseProvider);
    if (choice.value case final value?) {
      await saveRecord(db, metric, day, value);
      return;
    }
    await deleteRecord(db, metric, day);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: const Text('Registro excluído'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => saveRecord(db, metric, day, current!),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    final title = _day == _today
        ? 'Hoje'
        : _day == addDays(_today, -1)
        ? 'Ontem'
        : '${_day.day} de ${_months[_day.month - 1]}';

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        titleSpacing: 24,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
            ),
            Text(
              _fullDate(_day),
              style: const TextStyle(fontSize: 16, color: AppColors.muted),
            ),
          ],
        ),
        actions: const [BackupMenu()],
      ),
      body: switch (history) {
        AsyncValue(:final value?) => _records(value),
        AsyncValue(hasError: true) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Não foi possível abrir seus dados. Feche o app e abra de novo.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _records(History history) {
    final key = dayKey(_day);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Swipe right for the day before, left for the day after.
      onHorizontalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed != 0) _goTo(addDays(_day, speed > 0 ? -1 : 1));
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _WeekStrip(
            day: _day,
            today: _today,
            hasRecords: (day) =>
                history.values.any((days) => days.containsKey(dayKey(day))),
            onPick: _goTo,
          ),
          const SizedBox(height: 16),
          _WeightCard(
            weights: history[Metric.weight]!,
            day: _day,
            avatar: _avatar(history[Metric.weight]!),
            onEdit: () => _edit(Metric.weight, history[Metric.weight]![key]),
          ),
          for (final (metric, name, hint) in const [
            (Metric.sleep, 'Sono', 'Da última noite'),
            (Metric.steps, 'Passos', 'Opcional'),
          ])
            _RecordCard(
              metric: metric,
              name: name,
              hint: hint,
              value: history[metric]![key],
              onEdit: () => _edit(metric, history[metric]![key]),
            ),
        ],
      ),
    );
  }

  // Nothing until there is a weight, then a button until there is a height.
  Widget? _avatar(Map<String, num> weights) {
    final weight = bodyWeight(weights, _day);
    final height = ref.watch(heightProvider);
    if (weight == null || !height.hasValue) return null;
    if (height.value case final height?) {
      return Semantics(
        button: true,
        label: 'Seu avatar. Ver sua evolução',
        child: GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const EvolutionScreen()),
          ),
          child: Avatar(weightKg: weight, heightCm: height, size: 224),
        ),
      );
    }
    return TextButton(
      onPressed: () => askHeight(context, ref, null),
      child: const Text('Criar meu avatar', textAlign: TextAlign.center),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.day,
    required this.today,
    required this.hasRecords,
    required this.onPick,
  });

  final DateTime day;
  final DateTime today;
  final bool Function(DateTime day) hasRecords;
  final void Function(DateTime day) onPick;

  @override
  Widget build(BuildContext context) {
    final monday = addDays(day, 1 - day.weekday);
    final isLastWeek = !addDays(monday, 7).isBefore(addDays(today, 1));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Semana anterior',
            onPressed: () => onPick(addDays(day, -7)),
            icon: const Icon(Icons.chevron_left),
          ),
          for (var i = 0; i < 7; i++)
            Expanded(child: _dayButton(addDays(monday, i))),
          IconButton(
            tooltip: 'Próxima semana',
            onPressed: isLastWeek ? null : () => onPick(addDays(day, 7)),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _dayButton(DateTime date) {
    final selected = date == day;
    final isFuture = date.isAfter(today);
    final recorded = hasRecords(date);
    final color = selected
        ? AppColors.background
        : isFuture
        ? AppColors.disabled
        : AppColors.white;
    return Semantics(
      button: true,
      selected: selected,
      enabled: !isFuture,
      label: _fullDate(date) + (recorded ? ', com registros' : ''),
      excludeSemantics: true,
      onTap: isFuture ? null : () => onPick(date),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isFuture ? null : () => onPick(date),
        child: Container(
          height: 62,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: selected
              ? BoxDecoration(
                  color: AppColors.orange,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: glow(AppColors.orange),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _weekdays[date.weekday - 1].substring(0, 3),
                maxLines: 1,
                style: TextStyle(fontSize: 13, color: color),
              ),
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              Container(
                width: 14,
                height: 3,
                decoration: BoxDecoration(
                  color: !recorded
                      ? Colors.transparent
                      : selected
                      ? AppColors.background
                      : AppColors.green,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.weights,
    required this.day,
    required this.avatar,
    required this.onEdit,
  });

  final Map<String, num> weights;
  final DateTime day;
  final Widget? avatar;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final weight = weights[dayKey(day)];
    final average = weekAverage(weights, day);
    final before = weekAverage(weights, addDays(day, -7));
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _numbers(weight, average, before)),
              if (avatar case final avatar?)
                SizedBox(width: 112, child: avatar),
            ],
          ),
          if (average != null) ...[
            const SizedBox(height: 14),
            Semantics(
              label: 'Peso dos últimos 14 dias e média de 7 dias',
              child: CustomPaint(
                size: const Size(double.infinity, 76),
                painter: _TrendPainter(weights, day),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _numbers(num? weight, double? average, double? before) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Peso',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (weight == null)
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: glow(AppColors.green),
            ),
            child: FilledButton(
              onPressed: onEdit,
              child: const Text('Registrar peso'),
            ),
          )
        else ...[
          FittedBox(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  formatRecord(Metric.weight, weight),
                  style: numberStyle(80),
                ),
                const SizedBox(width: 6),
                Text(
                  'kg',
                  style: numberStyle(26).copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: onEdit,
            child: const Text('Corrigir', semanticsLabel: 'Corrigir peso'),
          ),
        ],
        if (average != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _stat(
                  'Média 7 dias',
                  '${formatRecord(Metric.weight, average)} kg',
                ),
              ),
              Expanded(
                child: _stat(
                  'Na semana',
                  before == null ? '–' : _change(average - before),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _stat(String name, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(name, style: const TextStyle(fontSize: 14, color: AppColors.muted)),
      Text(
        value,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
    ],
  );

  String _change(double kg) {
    final text = formatRecord(Metric.weight, kg.abs());
    if (text == '0,0') return '0,0 kg';
    return '${kg > 0 ? '+' : '−'}$text kg';
  }
}

// Dots are the weights and the line is the 7-day average, for the last 14 days.
class _TrendPainter extends CustomPainter {
  _TrendPainter(this.weights, this.day);

  final Map<String, num> weights;
  final DateTime day;

  @override
  void paint(Canvas canvas, Size size) {
    final dots = <(int, double)>[];
    final line = <(int, double)>[];
    for (var i = 0; i < 14; i++) {
      final date = addDays(day, i - 13);
      if (weights[dayKey(date)] case final weight?) {
        dots.add((i, weight.toDouble()));
      }
      if (weekAverage(weights, date) case final average?) {
        line.add((i, average));
      }
    }

    final values = [for (final (_, kg) in dots.followedBy(line)) kg]..sort();
    final low = values.first;
    final range = values.last - low;
    Offset place((int, double) point) {
      final (i, kg) = point;
      final height = range == 0 ? 0.5 : (kg - low) / range;
      return Offset(
        6 + (size.width - 12) * i / 13,
        size.height - 6 - (size.height - 12) * height,
      );
    }

    for (final dot in dots) {
      canvas.drawCircle(place(dot), 3, Paint()..color = AppColors.muted);
    }
    final path = Path()
      ..addPolygon([for (final point in line) place(point)], false);
    final stroke = Paint()
      ..color = AppColors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = AppColors.green.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.weights != weights || old.day != day;
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.metric,
    required this.name,
    required this.hint,
    required this.value,
    required this.onEdit,
  });

  final Metric metric;
  final String name;
  final String hint;
  final num? value;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return _Card(
      onTap: onEdit,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  hint,
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (value case final value?)
            Text(formatRecord(metric, value), style: numberStyle(34))
          else
            const Text(
              'Registrar',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.green,
              ),
            ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: child,
          ),
        ),
      ),
    );
  }
}
