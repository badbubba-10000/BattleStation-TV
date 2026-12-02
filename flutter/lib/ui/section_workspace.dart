import 'package:iptvmac/app/device.dart';
import 'settings_edit_session.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One destination in a multi-category workspace. The builder is invoked only
/// after the destination has been visited, so opening the workspace does not
/// start unrelated account or network operations.
class WorkspaceSection {
  const WorkspaceSection({
    required this.id,
    required this.label,
    required this.icon,
    required this.description,
    required this.builder,
    this.onSelected,
  });

  final String id;
  final String label;
  final Widget icon;
  final String description;
  final WidgetBuilder builder;
  final VoidCallback? onSelected;
}

/// Shared secondary navigation for multi-category screens. On wide displays
/// the navigation and content scroll independently. Narrow displays use a
/// horizontal category strip, not a dropdown or another full-screen route.
class SectionWorkspace extends StatefulWidget {
  const SectionWorkspace({
    super.key,
    required this.sections,
    this.initialId,
    this.activeOnly = false,
    this.beforeSelect,
    this.editSession,
    this.groups = const {},
  }) : assert(sections.length > 0);

  /// Optional category headings and ordered destination IDs.
  final Map<String, List<String>> groups;
  final SettingsEditSession? editSession;
  final Future<bool> Function()? beforeSelect;
  static bool open(BuildContext context, String id) {
    final state = context.findAncestorStateOfType<_SectionWorkspaceState>();
    if (state == null || !state.widget.sections.any((s) => s.id == id)) {
      return false;
    }
    state.select(id);
    return true;
  }

  final List<WorkspaceSection> sections;
  final String? initialId;
  final bool activeOnly;

  @override
  State<SectionWorkspace> createState() => _SectionWorkspaceState();
}

class _SectionWorkspaceState extends State<SectionWorkspace> {
  final panelNavigators = <String, GlobalKey<NavigatorState>>{};
  @override
  void initState() {
    super.initState();
    widget.editSession?.attachPanel(
      this,
      () => panelNavigators[selected]?.currentState?.canPop() ?? false,
    );
  }

  Widget panel(WorkspaceSection active) {
    if (widget.editSession == null ||
        !const {'help', 'about-updates', 'storage'}.contains(active.id)) {
      return Builder(builder: active.builder);
    }
    final key = panelNavigators.putIfAbsent(
      active.id,
      () => GlobalKey<NavigatorState>(),
    );
    return NavigatorPopHandler<Object?>(
      onPopWithResult: (_) => key.currentState?.pop(),
      child: HeroControllerScope.none(
        child: Navigator(
          key: key,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            requestFocus: false,
            builder: active.builder,
          ),
        ),
      ),
    );
  }

  late String selected = widget.initialId ?? widget.sections.first.id;
  final visited = <String>{};
  final menuScroll = ScrollController();
  // A traversal anchor, not a new focus scope. A nested scope can run the
  // Sources tile's autofocus while the primary TV rail already has focus.
  final panelFocus = FocusNode(
    debugLabel: 'Settings workspace content',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final menuFocus = <String, FocusNode>{};
  final groupFocus = <String, FocusNode>{};

  FocusNode groupNode(String name) => groupFocus.putIfAbsent(
    name,
    () => FocusNode(
      debugLabel: 'Workspace group $name',
      onKeyEvent: (node, event) {
        if (!isTelevision || event is! KeyDownEvent ||
            event.logicalKey != LogicalKeyboardKey.arrowRight ||
            activeGroup != name) {
          return KeyEventResult.ignored;
        }
        final tab = categoryNode(selected);
        if (tab.context?.mounted != true) return KeyEventResult.ignored;
        FocusTraversalPolicy.defaultTraversalRequestFocusCallback(tab);
        return KeyEventResult.handled;
      },
    ),
  );

  FocusNode categoryNode(String id) => menuFocus.putIfAbsent(
    id,
    () => FocusNode(debugLabel: 'Workspace category $id', onKeyEvent: enterPanel),
  );

  @override
  void dispose() {
    widget.editSession?.detachPanel(this);
    menuScroll.dispose();
    panelFocus.dispose();
    for (final node in [...menuFocus.values, ...groupFocus.values]) {
      node.dispose();
    }
    super.dispose();
  }

  void select(String id) async {
    if (selected != id &&
        widget.beforeSelect != null &&
        !await widget.beforeSelect!()) {
      return;
    }
    if (!mounted) return;
    final action = widget.sections
        .firstWhere((section) => section.id == id)
        .onSelected;
    if (action != null) {
      action();
      return;
    }
    if (selected == id) return;
    setState(() => selected = id);
  }

  KeyEventResult enterPanel(FocusNode node, KeyEvent event) {
    if (!widget.activeOnly ||
        event is! KeyDownEvent ||
        event.logicalKey != (widget.groups.isEmpty
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowDown)) {
      return KeyEventResult.ignored;
    }
    if (isTelevision && menuFocus[selected] != node) {
      // Do not let default directional traversal enter the previous panel.
      return KeyEventResult.handled;
    }
    // Enter only the currently mounted content, without traversing the
    // outer route or selecting a scope rather than an actual control.
    for (final target in panelFocus.traversalDescendants) {
      if (target is FocusScopeNode || target.context?.mounted != true) {
        continue;
      }
      FocusTraversalPolicy.defaultTraversalRequestFocusCallback(target);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Map<String, List<WorkspaceSection>> get grouped {
    final result = <String, List<WorkspaceSection>>{};
    for (final entry in widget.groups.entries) {
      final items = <WorkspaceSection>[
        for (final id in entry.value)
          ...widget.sections.where((s) => s.id == id),
      ];
      if (items.isNotEmpty) result[entry.key] = items;
    }
    final assigned = result.values.expand((v) => v).map((s) => s.id).toSet();
    final remaining = widget.sections.where((s) => !assigned.contains(s.id)).toList();
    if (remaining.isNotEmpty) result['Other'] = remaining;
    return result;
  }

  String get activeGroup => grouped.entries.firstWhere(
    (e) => e.value.any((s) => s.id == selected),
    orElse: () => grouped.entries.first,
  ).key;

  IconData groupIcon(String name) => switch (name) {
    'Settings Home' => Icons.home_outlined,
    'Appearance' => Icons.palette_outlined,
    'Content & Media' => Icons.movie_outlined,
    'Playback' => Icons.play_circle_outline,
    'Live TV & DVR' => Icons.live_tv,
    'Accounts & Sync' => Icons.people_outline,
    'Data & Storage' => Icons.storage_outlined,
    'Privacy & Network' => Icons.shield_outlined,
    'System & Updates' => Icons.settings_outlined,
    'Help & Support' => Icons.help_outline,
    _ => Icons.tune,
  };

  Widget groupNavigation(BuildContext context, bool wide) {
    final colors = Theme.of(context).colorScheme;
    final items = grouped.entries.map((entry) {
      final name = entry.key;
      final active = name == activeGroup;
      void openGroup() => select(entry.value.first.id);
      return Padding(
        padding: const EdgeInsets.all(3),
        child: wide ? ListTile(
          key: ValueKey('workspace-group-$name'),
          focusNode: groupNode(name),
          leading: Icon(groupIcon(name)),
          title: Text(name),
          selected: active,
          selectedTileColor: colors.secondaryContainer,
          selectedColor: colors.onSecondaryContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onTap: openGroup,
        ) : ChoiceChip(
          key: ValueKey('workspace-group-$name'),
          focusNode: groupNode(name),
          label: Text(name), selected: active,
          onSelected: (_) => openGroup(),
        ),
      );
    }).toList();
    return Card(
      margin: EdgeInsets.zero,
      child: Scrollbar(
        controller: menuScroll,
        child: SingleChildScrollView(
          controller: menuScroll,
          scrollDirection: wide ? Axis.vertical : Axis.horizontal,
          padding: const EdgeInsets.all(6),
          child: wide ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items) : Row(children: items),
        ),
      ),
    );
  }

  Widget groupTabs() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Row(children: [
      for (final section in grouped[activeGroup]!)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: ChoiceChip(
            key: ValueKey('workspace-category-${section.id}'),
            focusNode: categoryNode(section.id),
            label: Text(section.label),
            selected: selected == section.id,
            onSelected: (_) => select(section.id),
          ),
        ),
    ]),
  );

  Widget navigation(BuildContext context, bool wide) {
    final colors = Theme.of(context).colorScheme;
    final items = [
      for (final section in widget.sections)
        Padding(
          padding: const EdgeInsets.all(3),
          child: wide
              ? ListTile(
                  key: ValueKey('workspace-category-${section.id}'),
                  focusNode: categoryNode(section.id),
                  leading: section.icon,
                  title: Text(section.label),
                  selected: selected == section.id,
                  selectedTileColor: colors.secondaryContainer,
                  selectedColor: colors.onSecondaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onTap: () => select(section.id),
                )
              : ChoiceChip(
                  key: ValueKey('workspace-category-${section.id}'),
                  avatar: section.icon,
                  label: Text(section.label),
                  selected: selected == section.id,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => select(section.id),
                ),
        ),
    ];
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Scrollbar(
        controller: menuScroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: menuScroll,
          scrollDirection: wide ? Axis.vertical : Axis.horizontal,
          padding: const EdgeInsets.all(6),
          child: wide
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: items,
                )
              : Row(children: items),
        ),
      ),
    );
  }

  Widget workspace(BuildContext context, WorkspaceSection active) {
    return LayoutBuilder(
      builder: (context, bounds) => Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // On short landscape screens the tabs already identify the
            // active page. Reserve the scarce height for its actual controls.
            if (widget.groups.isEmpty || bounds.maxHeight >= 360)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: bounds.maxHeight.isFinite
                    ? (bounds.maxHeight * (widget.groups.isEmpty ? .4 : .22)).clamp(0.0, 200.0)
                    : 200,
              ),
              child: SingleChildScrollView(
                primary: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Row(
                    children: [
                      active.icon,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                widget.groups.isEmpty ? active.label : activeGroup,
                                key: const Key('workspace-heading'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            Text(
                              active.description,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.groups.isNotEmpty) groupTabs(),
            const Divider(height: 1),
            Expanded(
              child: widget.activeOnly
                  ? Focus(
                      focusNode: panelFocus,
                      child: KeyedSubtree(
                        key: ValueKey('workspace-panel-${active.id}'),
                        child: panel(active),
                      ),
                    )
                  : IndexedStack(
                      index: widget.sections.indexOf(active),
                      sizing: StackFit.expand,
                      children: [
                        for (final section in widget.sections)
                          ExcludeFocus(
                            key: ValueKey('workspace-panel-${section.id}'),
                            excluding: section.id != selected,
                            child: TickerMode(
                              enabled: section.id == selected,
                              child: visited.contains(section.id)
                                  ? Builder(builder: section.builder)
                                  : const SizedBox.shrink(),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.sections.any((s) => s.id == selected)) {
      selected = widget.sections.first.id;
    }
    visited.add(selected);
    final active = widget.sections.firstWhere((s) => s.id == selected);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compactLandscape = widget.groups.isNotEmpty &&
              constraints.maxHeight < 420 && constraints.maxWidth >= 560;
          final wide = compactLandscape ||
              (constraints.maxWidth >= (widget.groups.isEmpty ? 700 : 820) &&
              (widget.groups.isEmpty || MediaQuery.textScalerOf(context).scale(1) <= 1.4));
          // Keep the same content widget and scroll positions on resize. Only
          // the navigation direction and allocation of space change.
          return Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: wide ? (compactLandscape ? 184 : 216) : null,
                height: wide
                    ? null
                    : (68 * MediaQuery.textScalerOf(context).scale(1))
                          .clamp(68.0, 140.0)
                          .toDouble(),
                child: widget.groups.isEmpty ? navigation(context, wide) : groupNavigation(context, wide),
              ),
              SizedBox(width: wide ? 10 : 0, height: wide ? 0 : 10),
              Expanded(child: workspace(context, active)),
            ],
          );
        },
      ),
    );
  }
}
