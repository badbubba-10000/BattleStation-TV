import 'package:iptvmac/ui/page_notice.dart';
import 'settings_search_index.dart';
import 'development_appearance.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/ui/tv.dart';
import 'package:iptvmac/ui/section_workspace.dart';

import 'guided_tour.dart';
import 'interface_controls.dart';
import 'interface_layout.dart';
import 'visual_design_controls.dart';
import 'device_layout_controls.dart';
import 'interface_colors_screen.dart';
import 'customization_profiles_screen.dart';

import 'package:iptvmac/ui/settings_edit_session.dart';

class StudioWorkspace extends StatefulWidget {
  const StudioWorkspace({
    super.key,
    required this.children,
    required this.padding,
    this.unlockables,
    this.settingsSections,
    this.initialCategory,
    this.editSession,
  });
  final SettingsEditSession? editSession;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final Widget? unlockables;
  final List<WorkspaceSection>? settingsSections;
  final String? initialCategory;
  @override
  State<StudioWorkspace> createState() => _StudioWorkspaceState();
}

enum _StudioCategory {
  overview('Overview', 'Quick appearance and layout choices'),
  presets('Presets', 'Interface presets and theme previews'),
  colors('Colors', 'Appearance, accent and individual interface colors'),
  layout('Layout', 'Screen layout and poster size'),
  dashboard('Dashboard', 'Dashboard widgets and arrangement'),
  navigation('Navigation', 'Navigation and interface controls'),
  heroes('Hero Banners', 'Single, dual and carousel featured banners'),
  effects('Posters & Effects', 'Surface, poster, rounding and platform design'),
  devices('Device Profiles', 'Automatic and manual device layout profiles'),
  unlockables('Unlockables', 'Exclusive appearance rewards'),
  profiles('Profiles', 'Independent saved customization profiles'),
  sharing(
    'Import / Export',
    'Share & Restore, profiles, reset and import export',
  );

  const _StudioCategory(this.label, this.description);
  final String label;

  final String description;
}

Widget _studioIcon(_StudioCategory item) {
  return switch (item) {
    _StudioCategory.overview => const Icon(Icons.home_outlined),
    _StudioCategory.presets => const Icon(Icons.layers_outlined),
    _StudioCategory.colors => const Icon(Icons.palette_outlined),
    _StudioCategory.layout => const Icon(Icons.grid_view),
    _StudioCategory.dashboard => const Icon(Icons.widgets_outlined),
    _StudioCategory.navigation => const Icon(Icons.navigation_outlined),
    _StudioCategory.heroes => const Icon(Icons.movie_outlined),
    _StudioCategory.effects => const Icon(Icons.auto_awesome_outlined),
    _StudioCategory.devices => const Icon(Icons.desktop_windows),
    _StudioCategory.unlockables => const Icon(Icons.emoji_events_outlined),
    _StudioCategory.profiles => const Icon(Icons.people_outline),
    _StudioCategory.sharing => const Icon(
      Icons.settings_backup_restore_outlined,
    ),
  };
}

class _StudioWorkspaceState extends State<StudioWorkspace> {
  late final edits = widget.editSession ?? SettingsEditSession();
  late bool advanced = const {
    'navigation',
    'effects',
  }.contains(widget.initialCategory);
  String query = '';
  _StudioCategory selected = _StudioCategory.overview;
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  _StudioCategory? category(Widget child) {
    if (child is DeviceLayoutControls) return _StudioCategory.devices;
    if (child is InterfaceControls) return _StudioCategory.navigation;
    if (child is VisualDesignControls) return _StudioCategory.effects;
    if (child is Card && child.child is ListTile) {
      return _StudioCategory.colors;
    }
    for (final e in TourAnchors.customize.entries) {
      if (child.key == e.value) {
        return switch (e.key) {
          'Interface Presets' => _StudioCategory.presets,
          'Appearance' || 'Accent Color' => _StudioCategory.colors,
          'Dashboard Widgets' => _StudioCategory.dashboard,
          'Share & Restore' => _StudioCategory.sharing,
          _ => null,
        };
      }
    }
    return null;
  }

  List<_StudioCategory> get categories => [
    for (final item in _StudioCategory.values)
      if ((item != _StudioCategory.unlockables || widget.unlockables != null) &&
          (advanced ||
              (item != _StudioCategory.navigation &&
                  item != _StudioCategory.effects)))
        item,
  ];

  void select(_StudioCategory item) async {
    if (edits.hasGuard && !await edits.canLeave()) return;
    if (!mounted) return;
    search.clear();
    setState(() {
      query = '';
      selected = item;
    });
  }

  Widget navItem(_StudioCategory item, bool wide) {
    return Padding(
      padding: const EdgeInsets.all(3),
      child: wide
          ? ListTile(
              key: ValueKey('studio-category-${item.name}'),
              leading: _studioIcon(item),
              title: Text(item.label),
              selected: selected == item,
              selectedTileColor: Theme.of(context)
                  .colorScheme
                  .secondaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onTap: () => select(item),
            )
          : ChoiceChip(
              key: ValueKey('studio-category-${item.name}'),
              avatar: IconTheme.merge(
                data: const IconThemeData(size: 20),
                child: _studioIcon(item),
              ),
              label: Text(item.label),
              selected: selected == item,
              onSelected: (_) => select(item),
            ),
    );
  }

  Widget content(_StudioCategory item) {
    if (item == _StudioCategory.colors) {
      return InterfaceColorsScreen(
        key: const ValueKey('studio-panel-colors'),
        embedded: true,
        editSession: edits,
        intro: widget.children.where((w) => category(w) == item).toList(),
      );
    }
    if (item == _StudioCategory.profiles) {
      return const CustomizationProfilesScreen(embedded: true);
    }
    if (item == _StudioCategory.unlockables) return widget.unlockables!;
    return ListView(
      scrollCacheExtent: tvCache(1800),
      key: ValueKey('studio-panel-${item.name}'),
      padding: widget.padding,
      children: [
        if (item == _StudioCategory.overview) ...const [
          DevelopmentAppearanceCard(),
          _QuickDesign(),
        ],
        if (item == _StudioCategory.layout) const _QuickDesign(showHero: false),
        if (item == _StudioCategory.heroes)
          const _QuickDesign(showLayout: false),
        ...widget.children.where((w) => category(w) == item),
      ],
    );
  }

  Widget workspace() {
    final matching = categories
        .where(
          (item) => '${item.label} ${item.description}'.toLowerCase().contains(
            query.trim().toLowerCase(),
          ),
        )
        .toList();
    final active = query.trim().isEmpty
        ? selected
        : (matching.contains(selected)
              ? selected
              : (matching.isEmpty ? null : matching.first));
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (active != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  _studioIcon(active),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          active == _StudioCategory.sharing
                              ? 'Share & Restore'
                              : '${active.label} Settings',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(active.description),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: active == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No matching sections. Clear search or choose another category.',
                      ),
                    ),
                  )
                : content(active),
          ),
        ],
      ),
    );
  }

  // The installed Settings screen uses the same workspace for every category.
  // Category selection is local UI state; it never calls an appearance setter.
  Widget unifiedSettings(BuildContext context) {
    final sections = <WorkspaceSection>[
      ...widget.settingsSections!,
      for (final item in _StudioCategory.values.where(
        (i) => i != _StudioCategory.unlockables || widget.unlockables != null,
      ))
        WorkspaceSection(
          id: item == _StudioCategory.overview ? 'appearance' : item.name,
          label: switch (item) {
            _StudioCategory.overview => 'Overview',
            _StudioCategory.dashboard => 'Home Rows',
            _StudioCategory.effects => 'Effects',
            _ => item.label,
          },
          icon: _studioIcon(item),
          description: item.description,
          builder: (_) => content(item),
        ),
    ];
    final filter = query.trim().toLowerCase();
    final matching = sections
        .where(
          (section) =>
              matchesSettings(
                '${section.label} ${section.description}',
                filter,
              ) ||
              matchingSettings(section.id, filter).isNotEmpty,
        )
        .toList();
    return LayoutBuilder(
      builder: (context, bounds) {
        return Material(
          child: Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: bounds.maxHeight.isFinite
                      ? (bounds.maxHeight * .30).clamp(0.0, bounds.maxHeight < 420 ? 68.0 : 180.0)
                      : 180,
                ),
                child: SingleChildScrollView(
                  primary: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Column(
                      children: [
                        TvEditable(
                          builder: (_, node, readOnly, done) => TextField(
                            key: const Key('unified-settings-search'),
                            controller: search,
                            focusNode: node,
                            readOnly: readOnly,
                            onSubmitted: (_) => done(),
                            onChanged: (v) async {
                              if (edits.hasGuard && !await edits.canLeave()) {
                                search.text = query;
                                return;
                              }
                              if (mounted) setState(() => query = v);
                            },
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Search settings (background, reset, ratings...)',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: matching.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching sections. Clear search to continue.',
                        ),
                      )
                    : SectionWorkspace(
                        sections: matching,
                        initialId: widget.initialCategory ?? 'settings-home',
                        groups: const {
                          'Settings Home': ['settings-home'],
                          'Appearance': ['presets', 'appearance', 'themes', 'backgrounds', 'colors', 'layout', 'dashboard', 'effects', 'navigation', 'heroes', 'devices', 'profiles', 'sharing', 'unlockables'],
                          'Content & Media': ['metadata', 'collections', 'watchlists', 'hidden-titles', 'library'],
                          'Playback': ['general'],
                          'Live TV & DVR': ['live', 'recordings'],
                          'Accounts & Sync': ['sources', 'account'],
                          'Data & Storage': ['storage', 'storage-locations'],
                          'Privacy & Network': ['privacy'],
                          'System & Updates': ['updates', 'recovery', 'about-updates'],
                          'Help & Support': ['help'],
                        },
                        beforeSelect: edits.canLeave,
                        editSession: edits,
                        activeOnly: true,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.settingsSections != null
      ? unifiedSettings(context)
      : Material(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Customization Studio',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('Simple')),
                            ButtonSegment(value: true, label: Text('Advanced')),
                          ],
                          selected: {advanced},
                          onSelectionChanged: (v) {
                            search.clear();
                            setState(() {
                              advanced = v.first;
                              selected = _StudioCategory.overview;
                              query = '';
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TvEditable(
                      builder: (_, node, readOnly, done) => TextField(
                        key: const Key('studio-search'),
                        controller: search,
                        focusNode: node,
                        readOnly: readOnly,
                        onSubmitted: (_) => done(),
                        onChanged: (v) => setState(() => query = v),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Find a customization category',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 720;
                      final panel = workspace();
                      final nav = Card(
                        margin: EdgeInsets.zero,
                        child: wide
                            ? SizedBox(
                                width: 208,
                                child: ListView(
                                  padding: const EdgeInsets.all(6),
                                  children: [
                                    for (final item in categories)
                                      navItem(item, true),
                                  ],
                                ),
                              )
                            : SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final item in categories)
                                      navItem(item, false),
                                  ],
                                ),
                              ),
                      );
                      return FocusTraversalGroup(
                        policy: ReadingOrderTraversalPolicy(),
                        child: wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  nav,
                                  const SizedBox(width: 12),
                                  Expanded(child: panel),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  nav,
                                  const SizedBox(height: 8),
                                  Expanded(child: panel),
                                ],
                              ),
                      );
                    },
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: TextButton.icon(
                  onPressed: () => select(_StudioCategory.sharing),
                  icon: const Icon(Icons.restore),
                  label: const Text('Show import, export & restore actions'),
                ),
              ),
            ],
          ),
        );
}

class _QuickDesign extends StatelessWidget {
  const _QuickDesign({this.showHero = true, this.showLayout = true});
  final bool showHero;
  final bool showLayout;
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>(),
        theme = m.prefs.bstvTheme,
        style = theme.interface;
    Future<void> apply(InterfaceLayout next) async {
      try {
        await m.applyBstvTheme(theme.withInterface(next));
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showPageNotice(
            const SnackBar(
              content: Text(
                'Could not save appearance. Previous appearance retained.',
              ),
            ),
          );
        }
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              showHero && showLayout
                  ? 'Quick appearance'
                  : (showHero ? 'Featured banners' : 'Screen layout'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (showHero)
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: const Key('hero-presentation'),
                initialValue: style.heroPresentation,
                decoration: const InputDecoration(
                  labelText: 'Featured banners',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'single',
                    child: Text('Single cinematic banner'),
                  ),
                  DropdownMenuItem(
                    value: 'dual',
                    child: Text('Two banners on wide screens'),
                  ),
                  DropdownMenuItem(
                    value: 'carousel',
                    child: Text('Manual featured carousel'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) apply(style.copyWith(heroPresentation: v));
                },
              ),
            if (showLayout)
              Text('Poster size: ${style.design.posterWidth.round()}'),
            if (showLayout)
              Slider(
                min: 96,
                max: 220,
                value: style.design.posterWidth,
                onChanged: (v) => apply(
                  style.copyWith(design: style.design.copyWith(posterWidth: v)),
                ),
              ),
            if (showLayout)
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: style.presentation,
                decoration: const InputDecoration(labelText: 'Screen layout'),
                items: const [
                  DropdownMenuItem(value: 'adaptive', child: Text('Adaptive')),
                  DropdownMenuItem(
                    value: 'streaming',
                    child: Text('Streaming Hub'),
                  ),
                  DropdownMenuItem(
                    value: 'classic',
                    child: Text('Existing dashboard'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) apply(style.copyWith(presentation: v));
                },
              ),
            const Text(
              'Advanced mode exposes platform density, navigation, surfaces and individual color controls. Banner changes preserve widget coordinates.',
            ),
          ],
        ),
      ),
    );
  }
}
