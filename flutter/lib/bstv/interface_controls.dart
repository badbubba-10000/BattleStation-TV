import 'package:iptvmac/ui/page_notice.dart';
// Shared Interface Revolution controls, 2026. GPLv3.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/identity.dart';

import 'package:iptvmac/ui/settings_group.dart';

import 'interface_layout.dart';
import 'customization_profiles_screen.dart';

class InterfaceControls extends StatelessWidget {
  const InterfaceControls({super.key});
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(), theme = model.prefs.bstvTheme;
    final style = theme.interface;
    final showTvGuide = BstvIdentity.name != 'GET ETV';
    Future<void> apply(InterfaceLayout next) async {
      try {
        await model.applyBstvTheme(theme.withInterface(next));
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showPageNotice(
            const SnackBar(content: Text('Could not save interface.')),
          );
        }
      }
    }

    return SettingsGroupGrid(children: [
      SettingsGroup(title: 'Screen and television', spacing: style.spacing, children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: const Key('interface-presentation'),
            initialValue: style.presentation,
            decoration: const InputDecoration(labelText: 'Screen layout'),
            items: const [
              DropdownMenuItem(
                value: 'adaptive',
                child: Text('Adaptive (Streaming Hub on TV)'),
              ),
              DropdownMenuItem(
                value: 'classic',
                child: Text('Existing layout'),
              ),
              DropdownMenuItem(
                value: 'streaming',
                child: Text('Streaming Hub'),
              ),
            ],
            onChanged: (v) {
              if (v != null) apply(style.copyWith(presentation: v));
            },
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: const Key('tv-density'),
            initialValue: style.tvDensity,
            decoration: const InputDecoration(
              labelText: 'Television interface density',
            ),
            items: const [
              DropdownMenuItem(
                value: 'extraCompact',
                child: Text('Extra Compact'),
              ),
              DropdownMenuItem(value: 'compact', child: Text('Compact')),
              DropdownMenuItem(value: 'standard', child: Text('Standard')),
              DropdownMenuItem(value: 'large', child: Text('Large')),
              DropdownMenuItem(value: 'extraLarge', child: Text('Extra Large')),
            ],
            onChanged: (v) {
              if (v != null) apply(style.copyWith(tvDensity: v));
            },
          ),
          Text('TV focus thickness: ${style.focusWidth.toStringAsFixed(1)}'),
          Slider(
            key: const Key('tv-focus-width'),
            min: 1,
            max: 4,
            divisions: 6,
            value: style.focusWidth,
            onChanged: (v) => apply(style.copyWith(focusWidth: v)),
          ),
          Text('TV focus corners: ${style.focusRadius.round()}'),
          Slider(
            min: 0,
            max: 24,
            divisions: 12,
            value: style.focusRadius,
            onChanged: (v) => apply(style.copyWith(focusRadius: v)),
          ),
          const Text(
            'TV focus color uses Individual interface colors → Focus. Changes affect TV only. Existing dashboard layouts are preserved.',
          ),

      ]),
      SettingsGroup(title: 'Navigation appearance', spacing: style.spacing, children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: const Key('interface-navigation'),
            initialValue: style.navigation,
            decoration: const InputDecoration(labelText: 'Navigation'),
            items: [
              for (final value in InterfaceLayout.navigationStyles)
                DropdownMenuItem(value: value, child: Text(value)),
            ],
            onChanged: (v) {
              if (v != null) apply(style.copyWith(navigation: v));
            },
          ),
          const Text(
            'Navigation position: Left, Right, Top, Bottom, or Adaptive',
          ),
          Text('Sidebar width: ${style.sidebarWidth.round()} px'),
          Slider(
            min: 72,
            max: 360,
            divisions: 24,
            value: style.sidebarWidth,
            onChanged: (v) => apply(style.copyWith(sidebarWidth: v)),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: const Key('navigation-label-style'),
            initialValue: style.navDisplay,
            decoration: const InputDecoration(labelText: 'Navigation buttons'),
            items: const [
              DropdownMenuItem(value: 'both', child: Text('Icons + text')),
              DropdownMenuItem(value: 'icons', child: Text('Icons only')),
              DropdownMenuItem(value: 'text', child: Text('Text only')),
            ],
            onChanged: (v) {
              if (v != null) apply(style.copyWith(navDisplay: v));
            },
          ),
      ]),
      SettingsGroup(title: 'Navigation visibility', spacing: style.spacing, children: [
          const Text('Visible navigation items (Settings cannot be hidden)'),
          for (final (index, label) in const <String>[
            'Home',
            'Live TV',
            'TV Guide',
            'Movies',
            'Series',
            'Downloads',
            'DVR',
            'Favorites',
            'Customize',
            'Settings',
            'Cloud Sync',
          ].indexed)
            if (index != 8 && index != 9 && (index != 2 || showTvGuide))
              SwitchListTile(
                dense: true,
                title: Text(label),
                value: !style.hiddenNavigation.contains(index),
                onChanged: (enabled) {
                  final hidden = [...style.hiddenNavigation];
                  if (enabled) {
                    hidden.remove(index);
                  } else if (!hidden.contains(index)) {
                    hidden.add(index);
                  }
                  apply(style.copyWith(hiddenNavigation: hidden));
                },
              ),
      ]),
      SettingsGroup(title: 'Navigation ordering', spacing: style.spacing, children: [
          for (final (index, label) in const <String>[
            'Home',
            'Live TV',
            'TV Guide',
            'Movies',
            'Series',
            'Downloads',
            'DVR',
            'Favorites',
            'Customize',
            'Settings',
            'Cloud Sync',
          ].indexed)
            if (index != 8 && !style.hiddenNavigation.contains(index) &&
                (index != 2 || showTvGuide))
              ListTile(
                dense: true,
                title: Text(label),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: 'Move up',
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: () {
                        final order = [
                          ...style.navigationOrder,
                          for (var i = 0; i < 11; i++)
                            if (!style.navigationOrder.contains(i)) i,
                        ];
                        final at = order.indexOf(index);
                        if (at > 0) {
                          final other = order[at - 1];
                          order[at - 1] = index;
                          order[at] = other;
                          apply(style.copyWith(navigationOrder: order));
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'Move down',
                      icon: const Icon(Icons.arrow_downward),
                      onPressed: () {
                        final order = [
                          ...style.navigationOrder,
                          for (var i = 0; i < 11; i++)
                            if (!style.navigationOrder.contains(i)) i,
                        ];
                        final at = order.indexOf(index);
                        if (at >= 0 && at < order.length - 1) {
                          final other = order[at + 1];
                          order[at + 1] = index;
                          order[at] = other;
                          apply(style.copyWith(navigationOrder: order));
                        }
                      },
                    ),
                  ],
                ),
              ),
          TextButton(
            onPressed: () => apply(
              style.copyWith(
                navigation: 'adaptive',
                sidebarWidth: 220,
                navDisplay: 'both',
                hiddenNavigation: [],
                navigationOrder: [],
              ),
            ),
            child: const Text('Reset navigation to defaults'),
          ),
      ]),
      SettingsGroup(title: 'Spacing, shape and motion', spacing: style.spacing, children: [
          Text('Dashboard margins / workspace spacing: ${style.spacing.round()}'),
          Slider(
            value: style.spacing,
            min: 4,
            max: 32,
            divisions: 14,
            onChanged: (v) => apply(style.copyWith(spacing: v)),
          ),
          Text('Card radius: ${style.radius.round()}'),
          Slider(
            value: style.radius,
            min: 0,
            max: 32,
            divisions: 16,
            onChanged: (v) => apply(style.copyWith(radius: v)),
          ),
          Text('Text scale: ${style.scale.toStringAsFixed(2)}'),
          Slider(
            value: style.scale,
            min: .85,
            max: 1.4,
            divisions: 11,
            onChanged: (v) => apply(style.copyWith(scale: v)),
          ),
          SwitchListTile(
            title: const Text('Reduced motion'),
            value: style.reducedMotion,
            onChanged: (v) => apply(style.copyWith(reducedMotion: v)),
          ),
      ]),
      SettingsGroup(title: 'Saved layouts', spacing: style.spacing, children: [
          TextButton(
            onPressed: () async {
              String name = 'My custom preset';
              final accepted = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Save Current Layout as Preset'),
                  content: TextFormField(
                    initialValue: name,
                    maxLength: 60,
                    onChanged: (v) => name = v,
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Save'),
                    ),
                  ],
                ),
              );
              if (accepted != true || !context.mounted) return;
              try {
                await model.applyCustomizationProfiles(
                  model.prefs.customizationProfiles.add(
                    name,
                    theme: model.prefs.bstvTheme,
                  ),
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showPageNotice(
                    const SnackBar(
                      content: Text(
                        'Could not save custom preset. Check its name and the 12-profile limit.',
                      ),
                    ),
                  );
                }
              }
            },
            child: const Text('Save Current Layout as Preset'),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const CustomizationProfilesScreen(),
              ),
            ),
            child: const Text('Manage custom presets / profiles'),
          ),
          TextButton(
            onPressed: model.prefs.previousInterface == null
                ? null
                : () async {
                    final previous = model.prefs.previousInterface!;
                    try {
                      await model.applyBstvTheme(previous);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showPageNotice(
                          const SnackBar(
                            content: Text(
                              'Previous layout could not be restored.',
                            ),
                          ),
                        );
                      }
                    }
                  },
            child: const Text('Restore Previous Layout'),
          ),
      ]),
    ]);
  }
}
