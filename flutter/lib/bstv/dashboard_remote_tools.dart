import 'package:flutter/material.dart';

import 'dashboard_editor_model.dart';
import 'dashboard_model.dart';

/// Explicit editor-only buttons. Uses the same constraints, collision and undo
/// transaction as a pointer drag; watching/browsing never moves widgets.
class DashboardRemoteTools extends StatelessWidget {
  const DashboardRemoteTools({
    super.key,
    required this.editor,
    required this.selected,
    required this.onSelected,
    required this.configure,
  });
  final DashboardEditorModel editor;
  final String? selected;
  final ValueChanged<String> onSelected;
  final ValueChanged<DashboardInstance> configure;
  void transform(
    DashboardInstance item,
    double dx,
    double dy, {
    bool resize = false,
  }) {
    editor.beginTransform();
    editor.transform(
      item.id,
      Rect.fromLTWH(
        item.x + (resize ? 0 : dx),
        item.y + (resize ? 0 : dy),
        item.width + (resize ? dx : 0),
        item.height + (resize ? dy : 0),
      ),
      resize ? 'bottom-right' : 'move',
    );
    editor.endTransform();
  }

  @override
  Widget build(BuildContext context) {
    final items = editor.draft.widgets.where((w) => w.visible).toList();
    final item = items.where((w) => w.id == selected).firstOrNull;
    final step = editor.preferences.snap ? editor.preferences.gridSize : 4.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          DropdownButton<String>(
            key: const Key('remote-widget-selector'),
            hint: const Text('Select widget'),
            value: item?.id,
            items: [
              for (final w in items)
                DropdownMenuItem(
                  value: w.id,
                  child: Text(w.title ?? w.kind.name),
                ),
            ],
            onChanged: (v) {
              if (v != null) onSelected(v);
            },
          ),
          if (item != null) ...[
            TextButton(
              onPressed: item.locked ? null : () => editor.reorder(item.id, -1),
              child: const Text('Move earlier'),
            ),
            TextButton(
              onPressed: item.locked ? null : () => editor.reorder(item.id, 1),
              child: const Text('Move later'),
            ),
            for (final action in [
              ('Left', -step, 0.0),
              ('Right', step, 0.0),
              ('Up', 0.0, -step),
              ('Down', 0.0, step),
            ])
              TextButton(
                onPressed: item.locked
                    ? null
                    : () => transform(item, action.$2, action.$3),
                child: Text(action.$1),
              ),
            for (final action in [
              ('Narrower', -step, 0.0),
              ('Wider', step, 0.0),
              ('Shorter', 0.0, -step),
              ('Taller', 0.0, step),
            ])
              TextButton(
                onPressed: item.locked
                    ? null
                    : () => transform(item, action.$2, action.$3, resize: true),
                child: Text(action.$1),
              ),
            TextButton(
              onPressed: () => configure(item),
              child: const Text('Configure'),
            ),
            TextButton(
              onPressed: () => editor.remove(item.id),
              child: const Text('Remove'),
            ),
          ],
        ],
      ),
    );
  }
}
