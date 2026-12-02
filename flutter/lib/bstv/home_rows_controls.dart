import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';

import 'dashboard_model.dart';
import 'dashboard_editor_model.dart';
import 'theme_package.dart';

/// Settings quick controls use actual row instances, not legacy widget kinds.
class HomeRowsQuickControls extends StatefulWidget {
  const HomeRowsQuickControls({super.key, required this.apply});
  final Future<bool> Function(BstvThemePackage) apply;
  @override
  State<HomeRowsQuickControls> createState() => _HomeRowsQuickControlsState();
}

class _HomeRowsQuickControlsState extends State<HomeRowsQuickControls> {
  bool saving = false;
  Future<void> edit(
    DashboardLayout layout,
    void Function(DashboardEditorModel) change,
  ) async {
    if (saving) return;
    final theme = context.read<LibraryModel>().prefs.bstvTheme;
    final editor = DashboardEditorModel(layout, preferences: theme.editor);
    setState(() => saving = true);
    try {
      change(editor);
      await widget.apply(theme.withLayout(packDashboard(editor.draft)));
    } finally {
      editor.dispose();
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<LibraryModel>().prefs;
    final size = MediaQuery.sizeOf(context);
    final layout = prefs.bstvTheme.layoutFor(
      prefs.dashboardLayoutDevice(size.width, size.shortestSide),
    );
    final rows = [...layout.widgets]
      ..sort((a, b) {
        final y = a.y.compareTo(b.y);
        return y != 0 ? y : a.x.compareTo(b.x);
      });
    final locked = rows.any((row) => row.locked);
    return Column(
      children: [
        for (final (index, row) in rows.indexed)
          Card(
            child: ListTile(
              leading: Switch(
                key: ValueKey('home-toggle-${row.id}'),
                value: row.visible,
                onChanged: saving
                    ? null
                    : (enabled) => edit(
                        layout,
                        (editor) =>
                            editor.update(row.copyWith(visible: enabled)),
                      ),
              ),
              title: Tooltip(
                message:
                    row.title ?? DashboardRegistry.definitions[row.kind]!.title,
                child: Text(
                  row.title ?? DashboardRegistry.definitions[row.kind]!.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('home-earlier-${row.id}'),
                    tooltip: locked ? 'Unlock rows to reorder' : 'Move earlier',
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: saving || locked || index == 0
                        ? null
                        : () => edit(
                            layout,
                            (editor) => editor.reorder(row.id, -1),
                          ),
                  ),
                  IconButton(
                    key: ValueKey('home-later-${row.id}'),
                    tooltip: locked ? 'Unlock rows to reorder' : 'Move later',
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: saving || locked || index == rows.length - 1
                        ? null
                        : () => edit(
                            layout,
                            (editor) => editor.reorder(row.id, 1),
                          ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
