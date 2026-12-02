import 'background_scene.dart';

// BattleStation TV interface preset gallery and sandbox preview. GPLv3.
// No provider connections or actual artwork are accessed during preview.
import 'package:flutter/material.dart';
import 'package:iptvmac/ui/demo_preview_screen.dart';

import 'dashboard_model.dart';
import 'interface_presets.dart';
import 'identity.dart';
import 'preset_screen_preview.dart';

class BstvPresetPicker extends StatefulWidget {
  const BstvPresetPicker({super.key, required this.onApply});
  final Future<void> Function(BstvInterfacePreset preset) onApply;

  @override
  State<BstvPresetPicker> createState() => _BstvPresetPickerState();
}

class _BstvPresetPickerState extends State<BstvPresetPicker> {
  BstvInterfacePreset selected = BstvInterfacePreset.factoryPreset;
  DashboardDevice device = DashboardDevice.desktop;

  @override
  Widget build(BuildContext context) {
    final picker = KeyedSubtree(key: ValueKey(selected.name), child: DropdownButtonFormField<String>(
          key: const Key('bstv-preset-selector'),
          initialValue: selected.name,
          decoration: const InputDecoration(
            labelText: 'Interface preset',
            border: OutlineInputBorder(),
          ),
          isExpanded: true,
          items: [
            for (final preset in BstvInterfacePreset.all)
              DropdownMenuItem(
                value: preset.name,
                child: Text(
                  preset.isFactoryDefault
                      ? 'BattleStation Cinematic — Factory default'
                      : preset.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              setState(() {
                selected = BstvInterfacePreset.all.firstWhere(
                  (p) => p.name == value,
                );
              });
            }
          },
        ));
    final preview = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Preset Preview', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (selected.isFactoryDefault)
          const Text('BattleStation Cinematic — Factory default'),
        Text(selected.description),
        TextButton.icon(
          key: const Key('preset-isolated-demo'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  DemoPreviewScreen(previewTheme: selected.buildTheme()),
            ),
          ),
          icon: const Icon(Icons.preview_outlined),
          label: const Text('Try this preset in isolated Demo on this device'),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final entry in const {DashboardDevice.phone: 'Phone', DashboardDevice.tablet: 'Tablet', DashboardDevice.desktop: 'Desktop / TV preview'}.entries)
            ChoiceChip(label: Text(entry.value), selected: device == entry.key,
              onSelected: (_) => setState(() => device = entry.key)),
        ]),
        const SizedBox(height: 10),
        BstvPresetMiniature(preset: selected, device: device),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PresetScreenPreview(
                    preset: selected,
                    onApply: () => widget.onApply(selected),
                  ),
                ),
              ),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Full Preview'),
            ),
            FilledButton.icon(
              onPressed: () => widget.onApply(selected),
              icon: const Icon(Icons.check),
              label: const Text('Apply Preset'),
            ),
          ],
        ),
    ]);
    return LayoutBuilder(builder: (context, bounds) {
      final wide = bounds.maxWidth >= 720 && MediaQuery.textScalerOf(context).scale(1) <= 1.4;
      if (!wide) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [picker, const SizedBox(height: 12), preview]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 5, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          picker,
          const SizedBox(height: 8),
          SizedBox(height: 420, child: ListView.builder(
            primary: false, itemCount: BstvInterfacePreset.all.length,
            itemBuilder: (context, index) {
              final preset = BstvInterfacePreset.all[index];
              final background = preset.buildTheme().backgrounds.scopes['global'];
              return Card(child: ListTile(
                key: ValueKey('preset-choice-${preset.name}'),
                selected: selected == preset,
                selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
                leading: SizedBox(width: 72, height: 42, child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: background == null ? ColoredBox(color: Color(preset.accent)) : BackgroundScene(style: background),
                )),
                title: Text(preset.displayName),
                subtitle: preset.isFactoryDefault ? const Text('Factory default') : null,
                trailing: Icon(selected == preset ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                onTap: () => setState(() => selected = preset),
              ));
            },
          )),
        ])),
        const SizedBox(width: 12),
        Expanded(flex: 6, child: Card(child: Padding(padding: const EdgeInsets.all(12), child: preview))),
      ]);
    });
  }
}

class BstvPresetMiniature extends StatelessWidget {
  const BstvPresetMiniature({
    super.key,
    required this.preset,
    required this.device,
    this.expanded = false,
  });
  final BstvInterfacePreset preset;
  final DashboardDevice device;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = preset.buildTheme();
    final scheme = theme.colors
        .apply(
          ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Color(preset.accent),
              brightness: Brightness.dark,
            ),
          ),
        )
        .colorScheme;
    final layout = theme.layoutFor(device);
    final widgets = layout.widgets.where((item) => item.visible).toList()
      ..sort((a, b) {
        final row = a.y.compareTo(b.y);
        return row != 0 ? row : a.x.compareTo(b.x);
      });

    final canvasWidth = switch (device) {
      DashboardDevice.phone => 400.0,
      DashboardDevice.tablet => 800.0,
      DashboardDevice.desktop => 1200.0,
    };
    final contentHeight = widgets.fold<double>(300.0, (height, item) {
      final bottom = item.y + item.height;
      return bottom > height ? bottom : height;
    });

    return LayoutBuilder(
      builder: (context, bounds) {
        // The preview represents the preset's stored widget geometry.
        final maxScale = expanded ? 0.72 : 0.48;
        final scale = (bounds.maxWidth / canvasWidth)
            .clamp(0.05, maxScale)
            .toDouble();
        final maxHeight = expanded ? 620.0 : 255.0;
        final height = (contentHeight * scale + 38)
            .clamp(180.0, maxHeight)
            .toDouble();

        return Container(
          key: const Key('bstv-preset-live-preview'),
          width: double.infinity,
          height: height,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            children: [
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                color: scheme.surfaceContainerHighest,
                child: Row(
                  children: [
                    Icon(Icons.tv, size: 15, color: scheme.primary),
                    const SizedBox(width: 7),
                    const Text(
                      BstvIdentity.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (bounds.maxWidth >= 520)
                      for (final label in [
                        'Home',
                        'Live',
                        'Movies',
                        'Series',
                      ]) ...[
                        Text(label, style: const TextStyle(fontSize: 9)),
                        const SizedBox(width: 8),
                      ],
                  ],
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: Stack(
                    children: [
                      if (theme.backgrounds.scopes['global'] case final style?)
                        Positioned.fill(child: BackgroundScene(style: style)),
                      for (final item in widgets)
                        Positioned(
                          left: item.x * scale,
                          top: item.y * scale,
                          width: item.width * scale,
                          height: item.height * scale,
                          child: _PreviewTile(
                            item: item,
                            scheme: scheme,
                            expanded: expanded,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PreviewTile extends StatelessWidget {
  const _PreviewTile({
    required this.item,
    required this.scheme,
    required this.expanded,
  });

  final DashboardInstance item;
  final ColorScheme scheme;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final isFeatured = item.kind == DashboardKind.featured;
    final isGuide = item.kind == DashboardKind.guide;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          color: isFeatured
              ? scheme.primaryContainer
              : scheme.surfaceContainerHigh,
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DashboardRegistry.definitions[item.kind]!.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: expanded ? 12 : 9,
              ),
            ),
            const SizedBox(height: 5),
            Expanded(
              child: isFeatured
                  ? Row(
                      children: [
                        Icon(
                          Icons.movie_outlined,
                          size: expanded ? 38 : 24,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'FEATURED • SAMPLE CONTENT',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10),
                          ),
                        ),
                      ],
                    )
                  : isGuide
                  ? Column(
                      children: [
                        for (var i = 0; i < 3; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 44,
                                    child: Text(
                                      'CH ${i + 1}',
                                      style: const TextStyle(fontSize: 9),
                                    ),
                                  ),
                                  Expanded(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: scheme.primary.withValues(
                                          alpha: i == 0 ? 0.45 : 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    )
                  : Row(
                      children: [
                        for (var i = 0; i < 5; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(3),
                                  color: Color.lerp(
                                    scheme.primary,
                                    scheme.surfaceContainerHighest,
                                    i / 5,
                                  ),
                                ),
                              ),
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
}
