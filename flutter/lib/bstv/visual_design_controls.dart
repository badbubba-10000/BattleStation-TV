import 'package:iptvmac/ui/page_notice.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';

import 'package:iptvmac/ui/settings_group.dart';

import 'visual_design.dart';

class VisualDesignControls extends StatelessWidget {
  const VisualDesignControls({super.key});
  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>(), theme = m.prefs.bstvTheme;
    final design = theme.interface.design;
    Future<void> set(VisualDesign next) async {
      try {
        await m.applyBstvTheme(
          theme.withInterface(theme.interface.copyWith(design: next)),
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showPageNotice(
            const SnackBar(
              content: Text(
                'Appearance could not be saved. Previous settings retained.',
              ),
            ),
          );
        }
      }
    }

    Widget slider(
      String label,
      double value,
      double min,
      double max,
      VisualDesign Function(double) update,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ${value.toStringAsFixed(1)}'),
        Slider(
          value: value,
          min: min,
          max: max,
          onChanged: (v) => set(update(v)),
        ),
      ],
    );
    return SettingsGroupGrid(
      children: [
        SettingsGroup(
          title: 'Surface and poster design',
          spacing: theme.interface.spacing,
          children: [
            SwitchListTile(
              title: const Text('Gradient card outlines'),
              value: design.gradientBorders,
              onChanged: (v) => set(design.copyWith(gradientBorders: v)),
            ),
            SwitchListTile(
              title: const Text('Layered panel shading'),
              value: design.layeredSurfaces,
              onChanged: (v) => set(design.copyWith(layeredSurfaces: v)),
            ),
            slider(
              'Border thickness',
              design.borderWidth,
              0,
              4,
              (v) => design.copyWith(borderWidth: v),
            ),
            slider(
              'Border opacity',
              design.borderOpacity,
              0,
              1,
              (v) => design.copyWith(borderOpacity: v),
            ),
            slider(
              'Panel opacity',
              design.panelOpacity,
              .65,
              1,
              (v) => design.copyWith(panelOpacity: v),
            ),
            slider(
              'Surface elevation',
              design.depth,
              0,
              6,
              (v) => design.copyWith(depth: v),
            ),
            slider(
              'Poster corners',
              design.posterRadius,
              0,
              28,
              (v) => design.copyWith(posterRadius: v),
            ),
            slider(
              'Control and dialog corners',
              design.controlRadius,
              0,
              28,
              (v) => design.copyWith(controlRadius: v),
            ),
            slider(
              'Poster width',
              design.posterWidth,
              96,
              220,
              (v) => design.copyWith(posterWidth: v),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Platform content density',
          spacing: theme.interface.spacing,
          children: [
            slider(
              'Phone content density',
              design.phoneDensity,
              .85,
              1.3,
              (v) => design.copyWith(phoneDensity: v),
            ),
            slider(
              'Tablet content density',
              design.tabletDensity,
              .85,
              1.3,
              (v) => design.copyWith(tabletDensity: v),
            ),
            slider(
              'Windows content density',
              design.desktopDensity,
              .85,
              1.3,
              (v) => design.copyWith(desktopDensity: v),
            ),
            const Text(
              'Density adjusts media dimensions, not the entire screen or touch targets. TV density remains independently configurable above.',
            ),
            TextButton(
              onPressed: () => set(const VisualDesign()),
              child: const Text('Reset surface and content design'),
            ),
          ],
        ),
      ],
    );
  }
}
