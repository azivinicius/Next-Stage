import 'package:material_ui/material_ui.dart';

import '../theme.dart';

// A card of a list whose order changes by dragging the handle on the right.
class DraggableCard extends StatelessWidget {
  const DraggableCard({
    super.key,
    required this.index,
    required this.onTap,
    required this.child,
  });

  final int index;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 0, 14),
                  child: child,
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Icon(Icons.drag_handle, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Without this, the card gets a dark rectangle behind it while it is dragged.
Widget draggedCard(Widget child, int index, Animation<double> animation) =>
    Material(type: MaterialType.transparency, child: child);
