import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/ui/settings_group.dart';
import 'package:iptvmac/ui/settings_edit_session.dart';
import 'package:iptvmac/ui/section_workspace.dart';

import 'accent_picker.dart';
import 'background_assets.dart';
import 'background_model.dart';
import 'background_scene.dart';
import 'core_services.dart';
import 'identity.dart';
import 'theme_package.dart';

class BackgroundEditor extends StatefulWidget {
  const BackgroundEditor({super.key});
  @override
  State<BackgroundEditor> createState() => _BackgroundEditorState();
}

class _BackgroundEditorState extends State<BackgroundEditor> {
  SettingsEditSession? edits;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context
        .findAncestorWidgetOfExactType<SectionWorkspace>()
        ?.editSession;
    if (!identical(edits, session)) {
      edits?.detach(this);
      edits = session;
      edits?.attach(this, canLeave);
    }
  }

  Future<bool> canLeave() async {
    if (busy) return false;
    if (!dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard background changes?'),
        content: const Text(
          'These changes have not been applied to your saved profile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  void dispose() {
    edits?.detach(this);
    super.dispose();
  }

  late final LibraryModel model = context.read<LibraryModel>();
  late final assets = context.read<CoreServices>().backgroundAssets;
  late BstvThemePackage original = model.prefs.bstvTheme;
  late final profile = model.prefs.customizationProfiles.activeId;
  late BackgroundSet draft = original.backgrounds;
  late Future<List<String>> files = assets.list();
  String scope = 'global', message = '';
  bool busy = false;
  bool get navy => BstvIdentity.name == 'GET ETV';
  BackgroundStyle get selected =>
      draft.scopes[scope] ??
      BackgroundStyle.fromJson({
        'color': navy ? 0xFF050D19 : 0xFF060D18,
        'color2': navy ? 0xFF152B40 : 0xFF142638,
      });
  bool get dirty =>
      draft.toJson().toString() != original.backgrounds.toJson().toString();
  void edit(Map<String, dynamic> values) =>
      setState(() => draft = draft.set(scope, selected.copy(values)));
  Future<void> color(String key) async {
    final value = await chooseCustomAccent(
      context,
      selected.color(key),
      allowAlpha: true,
    );
    if (value != null && mounted) edit({key: value});
  }

  Future<void> importImage() async {
    setState(() => busy = true);
    try {
      final file = await FilePicker.pickFile(type: FileType.any);
      if (file == null) return;
      final size = await file.length();
      if (size == null || size > BackgroundAssets.maxBytes) {
        throw const FormatException('Image must be 8 MB or smaller.');
      }
      final bytes = Uint8List.fromList(await file.readAsBytes());
      final id = await BackgroundAssets.validate(bytes);
      await assets.install({id: bytes});
      if (!mounted) return;
      setState(() {
        draft = draft.set(scope, selected.copy({'kind': 'image', 'asset': id}));
        files = assets.list();
        message = 'Image is stored locally. Apply to use it in this profile.';
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => message = e is FormatException
              ? e.message
              : 'Image import failed; current theme preserved.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (model.prefs.customizationProfiles.activeId != profile ||
        model.prefs.bstvTheme.encode() != original.encode()) {
      setState(
        () => message =
            'The profile changed. Reopen Backgrounds before applying.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      await model.applyBstvTheme(original.withBackgrounds(draft));
      if (mounted) {
        setState(() {
          original = model.prefs.bstvTheme;
          draft = original.backgrounds;
          message =
              'Backgrounds applied. Existing media and accounts are unchanged.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message =
              'Backgrounds could not be saved; previous theme retained.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void preview() => showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      child: SizedBox(
        width: 1100,
        height: 700,
        child: Stack(
          fit: StackFit.expand,
          children: [
            BackgroundScene(style: selected, load: assets.read),
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Close preview'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Backgrounds${dirty ? ' · Unsaved changes' : ''}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Local artwork and original vector compositions. Preview changes here, then Apply. High contrast uses the accessible solid background.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: DropdownButton<String>(
                      key: const Key('background-scope'),
                      isExpanded: true,
                      value: scope,
                      items: [
                        const DropdownMenuItem(
                          value: 'global',
                          child: Text('Whole app'),
                        ),
                        for (final device in [
                          'phone',
                          'tablet',
                          'desktop',
                          'television',
                        ])
                          DropdownMenuItem(
                            value: 'device:$device',
                            child: Text(
                              device == 'television' ? 'TV device' : device,
                            ),
                          ),
                        for (final section in BackgroundSet.sections)
                          DropdownMenuItem(
                            value: 'section:$section',
                            child: Text(section),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) => setState(() => scope = v!),
                    ),
                  ),
                  FilledButton(
                    key: const Key('background-apply'),
                    onPressed: busy || !dirty ? null : save,
                    child: const Text('Apply backgrounds'),
                  ),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            draft = original.backgrounds;
                            message = 'Unsaved background changes cancelled.';
                          }),
                    child: const Text('Cancel changes'),
                  ),
                  OutlinedButton(
                    onPressed: preview,
                    child: const Text('Full-size preview'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BackgroundScene(style: selected, load: assets.read),
                ),
              ),
              if (message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(message),
                ),
              if (selected.kind == 'image')
                FutureBuilder<Uint8List?>(
                  future: assets.read(selected.asset!),
                  builder: (_, s) =>
                      s.connectionState == ConnectionState.done &&
                          s.data == null
                      ? const Text(
                          'The background image is missing. Import it again or choose another background.',
                        )
                      : const SizedBox.shrink(),
                ),
              const SizedBox(height: 16),
              SettingsGroup(
                title: 'Background source',
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => edit({'kind': 'solid'}),
                        child: const Text('Solid color'),
                      ),
                      OutlinedButton(
                        onPressed: () => edit({'kind': 'gradient'}),
                        child: const Text('Gradient'),
                      ),
                      FilledButton.icon(
                        key: const Key('background-import'),
                        onPressed: busy ? null : importImage,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Import PNG / JPEG / WebP'),
                      ),
                      TextButton(
                        key: const Key('background-restore'),
                        onPressed: () => setState(() => draft = draft.set(
                              scope,
                              scope == 'global'
                                  ? BstvThemePackage.defaults().backgrounds.scopes['global']
                                  : null,
                            )),
                        child: const Text('Restore default for this scope'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (key, label) in [
                        ('color', 'Base color'),
                        ('color2', 'Gradient end'),
                        ('tint', 'Tint color'),
                      ])
                        OutlinedButton(
                          onPressed: () => color(key),
                          child: Text(label),
                        ),
                    ],
                  ),
                  const Text(
                    'Scope overrides: section, then device, then application. Restore removes this override. Imported originals are never moved or deleted.',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SettingsGroup(
                title: 'Adjustments',
                children: [
                  for (final (key, label, min, max) in [
                    ('brightness', 'Brightness', -1.0, 1.0),
                    ('contrast', 'Contrast', 0.0, 2.0),
                    ('opacity', 'Opacity', 0.0, 1.0),
                    ('blur', 'Blur', 0.0, 24.0),
                    ('tintIntensity', 'Tint intensity', 0.0, 1.0),
                    ('overlay', 'Readability overlay', 0.0, .9),
                    ('x', 'Horizontal alignment', -1.0, 1.0),
                    ('y', 'Vertical alignment', -1.0, 1.0),
                  ])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$label: ${selected.number(key).toStringAsFixed(2)}',
                        ),
                        Slider(
                          value: selected.number(key),
                          min: min,
                          max: max,
                          onChanged: (v) => edit({key: v}),
                        ),
                      ],
                    ),
                  DropdownButtonFormField<String>(
                    initialValue: selected.values['fit'],
                    decoration: const InputDecoration(labelText: 'Image fit'),
                    items: [
                      for (final (id, label) in [
                        ('fill', 'Fill'),
                        ('fit', 'Fit'),
                        ('stretch', 'Stretch'),
                        ('center', 'Center'),
                        ('tile', 'Tile'),
                      ])
                        DropdownMenuItem(value: id, child: Text(label)),
                    ],
                    onChanged: (v) => edit({'fit': v!}),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Built-in backgrounds',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Text(
                'Choose any original or preset-inspired background. All built-in designs work offline.',
              ),
              LayoutBuilder(
                builder: (c, b) {
                  final cols = b.maxWidth >= 900
                      ? 4
                      : b.maxWidth >= 600
                      ? 3
                      : 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final e in editionBackgrounds(navy))
                        SizedBox(
                          width: (b.maxWidth - (cols - 1) * 12) / cols,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.all(8),
                            ),
                            onPressed: () =>
                                edit({'kind': 'builtin', 'builtin': e.id}),
                            child: Column(
                              children: [
                                AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: BackgroundScene(
                                    style: BackgroundStyle.builtin(e.id),
                                  ),
                                ),
                                Text(e.name),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Imported images',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              FutureBuilder<List<String>>(
                future: files,
                builder: (_, s) => Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final id in s.data ?? <String>[])
                      SizedBox(
                        width: 160,
                        child: OutlinedButton(
                          onPressed: () => edit({'kind': 'image', 'asset': id}),
                          child: Column(
                            children: [
                              AspectRatio(
                                aspectRatio: 16 / 9,
                                child: BackgroundScene(
                                  style: BackgroundStyle.fromJson({
                                    'kind': 'image',
                                    'asset': id,
                                  }),
                                  load: assets.read,
                                ),
                              ),
                              const Text('Local image'),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
