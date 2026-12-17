import 'package:material_ui/material_ui.dart';

import '../theme.dart';

// A row of options where one is always selected.
class ChoiceBar<T> extends StatelessWidget {
  const ChoiceBar({
    super.key,
    required this.options,
    required this.selected,
    required this.color,
    required this.onChanged,
  });

  final Map<T, String> options;
  final T selected;
  final Color color;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final MapEntry(key: option, value: label) in options.entries)
            Expanded(child: _option(option, label)),
        ],
      ),
    );
  }

  Widget _option(T option, String label) {
    final isSelected = option == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(option),
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? AppColors.background : AppColors.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
