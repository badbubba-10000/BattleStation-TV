import 'package:iptvmac/ui/page_notice.dart';
import 'package:iptvmac/app/device.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/ui/theme.dart';

import 'accent_picker.dart';
import 'interface_colors.dart';
import 'interface_gradient.dart';
import 'identity.dart';

import 'package:iptvmac/ui/settings_edit_session.dart';
import 'package:iptvmac/ui/tv.dart';

const colorGroups = <String, List<InterfaceColorRole>>{
  'General appearance': [
    InterfaceColorRole.background,
    InterfaceColorRole.dashboardBackground,
    InterfaceColorRole.surface,
    InterfaceColorRole.primary,
    InterfaceColorRole.secondary,
  ],
  'Text': [
    InterfaceColorRole.text,
    InterfaceColorRole.secondaryText,
    InterfaceColorRole.disabled,
    InterfaceColorRole.widgetTitle,
  ],
  'Navigation': [
    InterfaceColorRole.navigation,
    InterfaceColorRole.selection,
    InterfaceColorRole.hover,
    InterfaceColorRole.focus,
    InterfaceColorRole.icon,
  ],
  'Dashboard': [
    InterfaceColorRole.widgetBackground,
    InterfaceColorRole.hero,
    InterfaceColorRole.card,
    InterfaceColorRole.border,
  ],
  'Controls': [
    InterfaceColorRole.button,
    InterfaceColorRole.buttonText,
    InterfaceColorRole.switchColor,
    InterfaceColorRole.checkbox,
    InterfaceColorRole.slider,
    InterfaceColorRole.progress,
  ],
  'Windows and menus': [
    InterfaceColorRole.dialog,
    InterfaceColorRole.input,
    InterfaceColorRole.divider,
  ],
  'Video player': [
    InterfaceColorRole.playerOverlay,
    InterfaceColorRole.playerControls,
  ],
  'Guide, EPG and DVR': [
    InterfaceColorRole.guideBackground,
    InterfaceColorRole.guideProgramme,
    InterfaceColorRole.dvrBackground,
  ],
  'Calendar and scheduling': [InterfaceColorRole.calendar],
  'Notifications and status': [
    InterfaceColorRole.notification,
    InterfaceColorRole.error,
  ],
};
String colorLabel(InterfaceColorRole role) => switch (role) {
  InterfaceColorRole.background => 'Application background',
  InterfaceColorRole.dashboardBackground => 'Dashboard background',
  InterfaceColorRole.surface => 'Surface and panel backgrounds',
  InterfaceColorRole.text => 'Primary text',
  InterfaceColorRole.disabled => 'Disabled text and controls',
  InterfaceColorRole.hero => 'Hero banner background',
  InterfaceColorRole.card => 'Cards',
  InterfaceColorRole.input => 'Input and search fields',
  InterfaceColorRole.playerOverlay => 'Player overlay panels',
  InterfaceColorRole.playerControls => 'Player control icons',
  _ =>
    role.name
        .replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}')
        .replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()),
};

class InterfaceColorsScreen extends StatefulWidget {
  const InterfaceColorsScreen({
    super.key,
    this.embedded = false,
    this.intro = const [],
    this.editSession,
  });
  final bool embedded;
  final List<Widget> intro;
  final SettingsEditSession? editSession;
  @override
  State<InterfaceColorsScreen> createState() => _InterfaceColorsScreenState();
}

class _InterfaceColorsScreenState extends State<InterfaceColorsScreen> {
  late final model = context.read<LibraryModel>();
  late var original = model.prefs.bstvTheme;
  late var profile = model.prefs.customizationProfiles.activeId;
  late InterfaceColors draft = original.colors;
  final undo = <InterfaceColors>[];
  String query = '';
  bool saving = false, saved = false, previewOpen = true;
  bool get dirty =>
      draft.toJson().toString() != original.colors.toJson().toString();
  @override
  void initState() {
    super.initState();
    widget.editSession?.attach(this, leave);
  }

  @override
  void dispose() {
    widget.editSession?.detach(this);
    super.dispose();
  }

  void resetDraft() => setState(() {
    original = model.prefs.bstvTheme;
    profile = model.prefs.customizationProfiles.activeId;
    draft = original.colors;
    undo.clear();
    saved = false;
  });
  void change(InterfaceColors next) => setState(() {
    undo.add(draft);
    draft = next;
  });
  Future<bool> leave() async =>
      !dirty ||
      saved ||
      await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Discard color changes?'),
              content: const Text('Your saved appearance has not changed.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Keep Editing'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Discard'),
                ),
              ],
            ),
          ) ==
          true;
  void close() {
    if (widget.embedded) {
      resetDraft();
      return;
    }
    setState(() => saved = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> apply() async {
    setState(() => saving = true);
    try {
      if (model.prefs.customizationProfiles.activeId != profile) {
        throw StateError('Profile changed');
      }
      await model.applyBstvTheme(model.prefs.bstvTheme.withColors(draft));
      if (mounted) close();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showPageNotice(
          const SnackBar(
            content: Text(
              'Colors could not be saved. Check the active profile and retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget controls() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        children: [
          IconButton(
            tooltip: 'Undo color edit',
            onPressed: undo.isEmpty
                ? null
                : () => setState(() => draft = undo.removeLast()),
            icon: const Icon(Icons.undo),
          ),
          TextButton(
            onPressed: () => change(draft.copy(values: {}, gradients: {})),
            child: const Text('Reset all colors'),
          ),
          TextButton(
            onPressed: () async {
              if (await leave() && mounted) close();
            },
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: saving ? null : apply,
            child: const Text('Apply'),
          ),
        ],
      ),
    ),
  );

  Future<void> editColor(InterfaceColorRole role, ThemeData base) async {
    final color = await chooseCustomAccent(
      context,
      draft.current(role, base).toARGB32(),
      allowAlpha: true,
    );
    if (color != null && mounted) {
      change(
        draft.copy(
          values: {...draft.values, role.name: color},
          recent: [
            color,
            ...draft.recent.where((v) => v != color),
          ].take(24).toList(),
        ),
      );
    }
  }

  Future<void> rename(int index) async {
    final field = TextEditingController(text: paletteName(index));
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Rename color palette'),
        content: TvEditable(
          builder: (_, node, readOnly, done) => TextField(
            focusNode: node,
            readOnly: readOnly,
            onSubmitted: (_) => done(),
            controller: field,
            maxLength: 40,
            autofocus: !isTelevision,
            decoration: const InputDecoration(labelText: 'Palette name'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, field.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    field.dispose();
    if (result != null && result.isNotEmpty && mounted) {
      final names = [
        for (var i = 0; i < draft.palettes.length; i++) paletteName(i),
      ];
      names[index] = result;
      change(draft.copy(paletteNames: names));
    }
  }

  String paletteName(int i) =>
      i < draft.paletteNames.length && draft.paletteNames[i].isNotEmpty
      ? draft.paletteNames[i]
      : 'Palette ${i + 1}';
  Widget preview(ThemeData base) => Theme(
    data: MediaQuery.highContrastOf(context) ? base : draft.apply(base),
    child: Builder(
      builder: (c) {
        final colors = MediaQuery.highContrastOf(c)
            ? const InterfaceColors()
            : draft;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.current(InterfaceColorRole.dashboardBackground, base),
            gradient: colors.gradients['dashboardBackground']?.render(),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                color: colors.current(InterfaceColorRole.navigation, base),
                child: Column(
                  children: [
                    const Icon(Icons.home),
                    Container(
                      color: colors.current(InterfaceColorRole.selection, base),
                      padding: const EdgeInsets.all(8),
                      child: const Icon(Icons.movie),
                    ),
                    const Icon(Icons.video_library),
                    const Icon(Icons.settings),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      canRequestFocus: false,
                      readOnly: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Search movies and series',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 55,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.current(InterfaceColorRole.hero, base),
                        gradient: colors.gradients['hero']?.render(),
                      ),
                      child: const Text(
                        'Featured movie',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      'Your collection',
                      style: Theme.of(c).textTheme.titleMedium?.copyWith(
                        color: colors.current(
                          InterfaceColorRole.widgetTitle,
                          base,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final item in ['Movie', 'Series'])
                          Expanded(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Column(
                                  children: [
                                    const Icon(Icons.local_movies, size: 25),
                                    Text(item),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    FilledButton(
                      onPressed: () {},
                      child: const Text('Watch now'),
                    ),
                    Row(
                      children: [
                        Switch(value: true, onChanged: (_) {}),
                        const Expanded(
                          child: LinearProgressIndicator(value: .6),
                        ),
                      ],
                    ),
                    Slider(value: .6, onChanged: (_) {}),
                    Container(
                      color: colors.current(
                        InterfaceColorRole.notification,
                        base,
                      ),
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        'Download ready',
                        style: TextStyle(
                          color: base.colorScheme.onInverseSurface,
                        ),
                      ),
                    ),
                    Container(
                      color: colors.current(
                        InterfaceColorRole.playerOverlay,
                        base,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final icon in [
                            Icons.skip_previous,
                            Icons.play_arrow,
                            Icons.volume_up,
                          ])
                            Icon(
                              icon,
                              color: colors.current(
                                InterfaceColorRole.playerControls,
                                base,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  Widget category(String name, List<InterfaceColorRole> roles, ThemeData base) {
    final matches = roles
        .where(
          (r) =>
              query.isEmpty ||
              '$name ${colorLabel(r)}'.toLowerCase().contains(query),
        )
        .toList();
    if (matches.isEmpty) return const SizedBox.shrink();
    return Card(
      child: ExpansionTile(
        initiallyExpanded: true,
        title: Text(name),
        subtitle: Text('${matches.length} elements'),
        leading: IconButton(
          tooltip: 'Reset $name',
          icon: const Icon(Icons.restart_alt),
          onPressed: () => change(
            draft.copy(
              values: {...draft.values}
                ..removeWhere((k, v) => roles.any((r) => r.name == k)),
              gradients: {...draft.gradients}
                ..removeWhere((k, v) => roles.any((r) => r.name == k)),
            ),
          ),
        ),
        children: [
          LayoutBuilder(
            builder: (c, size) => GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: size.maxWidth >= 1050
                  ? 3
                  : size.maxWidth >= 560
                  ? 2
                  : 1,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio:
                  (size.maxWidth /
                      (size.maxWidth >= 1050
                          ? 3
                          : size.maxWidth >= 560
                          ? 2
                          : 1)) /
                  150,
              children: [
                for (final role in matches)
                  Builder(
                    builder: (_) {
                      final color = draft.current(role, base);
                      return Material(
                        child: ListTile(
                          key: Key('color-${role.name}'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                          title: Text(colorLabel(role)),
                          leading: Container(
                            width: 32,
                            height: 38,
                            decoration: BoxDecoration(
                              color: color,
                              border: Border.all(
                                color: base.colorScheme.outline,
                              ),
                              gradient: draft.gradients[role.name]?.render(),
                            ),
                          ),
                          subtitle: Text(
                            '${accentHex(color.toARGB32(), allowAlpha: true)} · ${(color.a * 100).round()}% opacity\n${draft.values.containsKey(role.name) ? 'Custom override' : 'Current theme default'}',
                          ),
                          isThreeLine: true,
                          onTap: () => editColor(role, base),
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Options for ${colorLabel(role)}',
                            onSelected: (action) async {
                              if (action == 'reset') {
                                change(
                                  draft.copy(
                                    values: {...draft.values}
                                      ..remove(role.name),
                                    gradients: {...draft.gradients}
                                      ..remove(role.name),
                                  ),
                                );
                              }
                              if (action == 'favorite') {
                                change(
                                  draft.copy(
                                    favorites: [
                                      color.toARGB32(),
                                      ...draft.favorites.where(
                                        (v) => v != color.toARGB32(),
                                      ),
                                    ].take(24).toList(),
                                  ),
                                );
                              }
                              if (action == 'gradient') {
                                final result = await showDialog<GradientEdit>(
                                  context: context,
                                  builder: (_) => GradientEditor(
                                    initial: draft.gradients[role.name],
                                    color: color.toARGB32(),
                                  ),
                                );
                                if (result != null && mounted) {
                                  change(
                                    draft.copy(
                                      gradients: {...draft.gradients}
                                        ..remove(role.name)
                                        ..addAll(
                                          result.value == null
                                              ? {}
                                              : {role.name: result.value!},
                                        ),
                                    ),
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'reset',
                                child: Text('Reset element'),
                              ),
                              const PopupMenuItem(
                                value: 'favorite',
                                child: Text('Favorite current color'),
                              ),
                              if (InterfaceColors.gradientRoles.contains(
                                role.name,
                              ))
                                const PopupMenuItem(
                                  value: 'gradient',
                                  child: Text('Solid / gradient background'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = original.interface.apply(
      Brand.theme(
        Theme.of(context).brightness,
        high: MediaQuery.highContrastOf(context),
        accentOverride: Color(original.accentArgb),
      ),
    );
    final background = Color.alphaBlend(
      draft.current(InterfaceColorRole.background, base),
      base.scaffoldBackgroundColor,
    );
    final foreground = Color.alphaBlend(
      draft.current(InterfaceColorRole.text, base),
      background,
    );
    final a = foreground.computeLuminance(), b = background.computeLuminance();
    final contrast = ((a > b ? a : b) + .05) / ((a < b ? a : b) + .05);
    return PopScope(
      canPop: widget.embedded || !dirty || saved,
      onPopInvokedWithResult: (popped, _) async {
        if (!widget.embedded && !popped && await leave() && mounted) close();
      },
      child: Scaffold(
        appBar: widget.embedded
            ? null
            : AppBar(
                title: Text('Interface Colors${dirty ? ' *' : ''}'),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(66),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: TvEditable(
                      builder: (_, node, readOnly, done) => TextField(
                        focusNode: node,
                        readOnly: readOnly,
                        onSubmitted: (_) => done(),
                        decoration: const InputDecoration(
                          labelText: 'Find an interface element',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (v) => setState(() => query = v.toLowerCase()),
                      ),
                    ),
                  ),
                ),
              ),
        bottomNavigationBar: widget.embedded ? null : controls(),
        body: LayoutBuilder(
          builder: (c, size) {
            final wide = size.maxWidth >= 1000;
            final sample = Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Live appearance preview'),
                SizedBox(
                  height: wide ? 440 : 195,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 350,
                      height: 440,
                      child: preview(base),
                    ),
                  ),
                ),
                if (contrast < 4.5)
                  Text(
                    'Readability warning: text/background ${contrast.toStringAsFixed(1)}:1 (4.5:1 recommended).',
                  ),
                if (MediaQuery.highContrastOf(context))
                  const Text('High-contrast system appearance takes priority.'),
              ],
            );
            final list = ListView(
              scrollCacheExtent: tvCache(2400),
              key: const Key('interface-colors-list'),
              padding: const EdgeInsets.all(10),
              children: [
                if (widget.embedded) ...[
                  Text(
                    'Interface Colors${dirty ? ' * Unsaved changes' : ''}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  TvEditable(
                    builder: (_, node, readOnly, done) => TextField(
                      key: const Key('interface-colors-search'),
                      focusNode: node,
                      readOnly: readOnly,
                      onSubmitted: (_) => done(),
                      decoration: const InputDecoration(
                        labelText: 'Find an interface element',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) => setState(() => query = v.toLowerCase()),
                    ),
                  ),
                  controls(),
                  ...widget.intro,
                ],
                if (!wide)
                  ExpansionTile(
                    key: const Key('interface-colors-preview'),
                    initiallyExpanded: false,
                    title: const Text('Preview'),
                    children: [sample],
                  ),
                const Text(
                  'Draft changes stay in this editor until Apply. Category arrows expand/collapse; menus provide individual resets, favorites and supported gradients.',
                ),
                for (final entry in colorGroups.entries.where(
                  (e) =>
                      BstvIdentity.name != 'GET ETV' ||
                      e.key != 'Guide, EPG and DVR',
                ))
                  category(entry.key, entry.value, base),
                Card(
                  child: ExpansionTile(
                    initiallyExpanded: true,
                    title: const Text('Color palettes'),
                    children: [
                      for (final group in [
                        ('Recent colors', draft.recent),
                        ('Favorite colors', draft.favorites),
                      ]) ...[
                        Text(group.$1),
                        Wrap(
                          children: [
                            for (final color in group.$2)
                              InputChip(
                                avatar: CircleAvatar(
                                  backgroundColor: Color(color),
                                ),
                                label: Text(accentHex(color)),
                                onPressed: () =>
                                    copyAccent(color, allowAlpha: true),
                                deleteIcon: Icon(
                                  draft.favorites.contains(color)
                                      ? Icons.star
                                      : Icons.star_border,
                                ),
                                deleteButtonTooltipMessage: 'Toggle favorite',
                                onDeleted: () => change(
                                  draft.copy(
                                    favorites: draft.favorites.contains(color)
                                        ? draft.favorites
                                              .where((v) => v != color)
                                              .toList()
                                        : [
                                            color,
                                            ...draft.favorites,
                                          ].take(24).toList(),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      OutlinedButton(
                        onPressed: draft.palettes.length >= 12
                            ? null
                            : () => change(
                                draft.copy(
                                  palettes: [
                                    ...draft.palettes,
                                    {...draft.values},
                                  ],
                                  paletteNames: [
                                    for (
                                      var i = 0;
                                      i < draft.palettes.length;
                                      i++
                                    )
                                      paletteName(i),
                                    'Palette ${draft.palettes.length + 1}',
                                  ],
                                ),
                              ),
                        child: const Text('Save palette'),
                      ),
                      for (var i = 0; i < draft.palettes.length; i++)
                        ListTile(
                          title: Text(paletteName(i)),
                          onTap: () => change(
                            draft.copy(values: {...draft.palettes[i]}),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Rename palette',
                                onPressed: () => rename(i),
                                icon: const Icon(Icons.edit),
                              ),
                              IconButton(
                                tooltip: 'Delete palette',
                                onPressed: () => change(
                                  draft.copy(
                                    palettes: [...draft.palettes]..removeAt(i),
                                    paletteNames: [
                                      for (
                                        var j = 0;
                                        j < draft.palettes.length;
                                        j++
                                      )
                                        if (j != i) paletteName(j),
                                    ],
                                  ),
                                ),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: list),
                  SizedBox(
                    width: 370,
                    child: SingleChildScrollView(child: sample),
                  ),
                ],
              );
            }
            return list;
          },
        ),
      ),
    );
  }
}

class GradientEdit {
  const GradientEdit(this.value);
  final InterfaceGradient? value;
}

class GradientEditor extends StatefulWidget {
  const GradientEditor({super.key, this.initial, required this.color});
  final InterfaceGradient? initial;
  final int color;
  @override
  State<GradientEditor> createState() => _GradientEditorState();
}

class _GradientEditorState extends State<GradientEditor> {
  late String kind = widget.initial == null
      ? 'solid'
      : widget.initial!.radial
      ? 'radial'
      : 'linear';
  late List<int> colors = [...?widget.initial?.colors];
  late double angle = widget.initial?.angle ?? 0,
      x = widget.initial?.x ?? 0,
      y = widget.initial?.y ?? 0;
  @override
  void initState() {
    super.initState();
    if (colors.isEmpty) colors = [widget.color, 0xff121722];
  }

  InterfaceGradient get gradient => InterfaceGradient(
    colors: colors,
    radial: kind == 'radial',
    angle: angle,
    x: x,
    y: y,
  );
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Background gradient'),
    content: SizedBox(
      width: 460,
      height: 430,
      child: ListView(
        children: [
          DropdownButton<String>(
            value: kind,
            isExpanded: true,
            items: [
              for (final v in ['solid', 'linear', 'radial'])
                DropdownMenuItem(value: v, child: Text(v)),
            ],
            onChanged: (v) => setState(() => kind = v!),
          ),
          Container(
            height: 80,
            decoration: BoxDecoration(
              color: Color(widget.color),
              gradient: kind == 'solid' ? null : gradient.render(),
            ),
          ),
          if (kind != 'solid') ...[
            for (var i = 0; i < colors.length; i++)
              ListTile(
                leading: CircleAvatar(backgroundColor: Color(colors[i])),
                title: Text(
                  'Stop ${i + 1}: ${accentHex(colors[i], allowAlpha: true)}',
                ),
                onTap: () async {
                  final picked = await chooseCustomAccent(
                    context,
                    colors[i],
                    allowAlpha: true,
                  );
                  if (picked != null && mounted) {
                    setState(() => colors[i] = picked);
                  }
                },
                trailing: IconButton(
                  tooltip: 'Remove stop',
                  onPressed: colors.length <= 2
                      ? null
                      : () => setState(() => colors.removeAt(i)),
                  icon: const Icon(Icons.remove),
                ),
              ),
            TextButton(
              onPressed: colors.length >= 8
                  ? null
                  : () => setState(() => colors.add(widget.color)),
              child: const Text('Add color stop'),
            ),
            if (kind == 'linear') ...[
              Text('Direction: ${angle.round()} degrees'),
              Slider(
                value: angle,
                max: 360,
                onChanged: (v) => setState(() => angle = v),
              ),
            ],
            if (kind == 'radial') ...[
              const Text('Center horizontally'),
              Slider(
                value: x,
                min: -1,
                onChanged: (v) => setState(() => x = v),
              ),
              const Text('Center vertically'),
              Slider(
                value: y,
                min: -1,
                onChanged: (v) => setState(() => y = v),
              ),
            ],
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          GradientEdit(kind == 'solid' ? null : gradient),
        ),
        child: const Text('Apply gradient'),
      ),
    ],
  );
}
