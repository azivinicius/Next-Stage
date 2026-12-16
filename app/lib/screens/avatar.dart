import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/local_database.dart';
import '../data/profile.dart';
import '../theme.dart';

class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.weightKg,
    required this.heightCm,
    required this.size,
  });

  final double weightKg;
  final double heightCm;

  // The height of the image on the screen. The width is half of it.
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _FloorGlow(),
      child: Image.asset(
        avatarImage(weightKg, heightCm),
        width: size / 2,
        height: size,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
  }
}

// The green light under the feet.
class _FloorGlow extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.965),
        width: size.width * 0.7,
        height: size.height * 0.035,
      ),
      Paint()
        ..color = AppColors.green.withValues(alpha: 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.height * 0.02),
    );
  }

  @override
  bool shouldRepaint(_FloorGlow old) => false;
}

// Asks for the height and saves it. Closing the dialog changes nothing.
Future<void> askHeight(
  BuildContext context,
  WidgetRef ref,
  double? current,
) async {
  final height = await showDialog<double>(
    context: context,
    builder: (_) => _HeightDialog(current),
  );
  if (height == null) return;
  await saveHeight(ref.read(localDatabaseProvider), height);
}

class _HeightDialog extends StatefulWidget {
  const _HeightDialog(this.current);

  final double? current;

  @override
  State<_HeightDialog> createState() => _HeightDialogState();
}

class _HeightDialogState extends State<_HeightDialog> {
  late final _field = TextEditingController(
    text: widget.current?.toStringAsFixed(0),
  );
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _save() {
    final height = parseHeight(_field.text);
    if (height == null) {
      setState(() => _error = 'Digite entre 100 e 250 cm.');
      return;
    }
    Navigator.pop(context, height);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.raised,
      title: const Text('Sua altura'),
      content: TextField(
        controller: _field,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onSubmitted: (_) => _save(),
        style: numberStyle(40),
        decoration: InputDecoration(
          labelText: 'Centímetros',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(onPressed: _save, child: const Text('Salvar')),
      ],
    );
  }
}
