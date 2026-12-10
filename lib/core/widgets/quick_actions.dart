import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'icon_bubble.dart';
import 'list_row.dart';

class QuickAction {
  const QuickAction({required this.icon, required this.label, required this.onSelected, this.description});
  final IconData icon;
  final String label;
  final String? description;
  final VoidCallback onSelected;
}

/// Round "+" button that opens a sheet with creation shortcuts (Nuevo cliente, Nuevo préstamo).
class QuickAddFab extends StatelessWidget {
  const QuickAddFab({super.key, required this.actions});
  final List<QuickAction> actions;

  Future<void> _open(BuildContext context) async {
    final chosen = await showModalBottomSheet<QuickAction>(
      context: context,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text('Crear', style: Theme.of(context).textTheme.titleLarge),
            ),
            for (final a in actions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListRow(
                  card: true,
                  leading: IconBubble(icon: a.icon, size: 44),
                  title: Text(a.label),
                  subtitle: a.description == null ? null : Text(a.description!),
                  showChevron: true,
                  onTap: () => Navigator.of(context).pop(a),
                ),
              ),
          ],
        ),
      ),
    );
    chosen?.onSelected();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: floatingShadow),
      child: FloatingActionButton(
        heroTag: 'quick-add',
        tooltip: 'Crear',
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        onPressed: () => _open(context),
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}
