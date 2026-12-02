import 'package:iptvmac/ui/page_notice.dart';
import 'package:iptvmac/ui/appearance_notice.dart';
import 'package:iptvmac/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/ui/settings_group.dart';

import 'identity.dart';
export 'premium_appearance.dart';
import 'premium_appearance.dart';

/// Development looks are explicit choices; loading an old profile never applies one.

class DevelopmentAppearanceCard extends StatelessWidget {
  const DevelopmentAppearanceCard({super.key});
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>(),
        navy = BstvIdentity.name == 'GET ETV';
    final name = navy ? 'Navy Command' : 'BattleStation Midnight';
    return SettingsGroup(
      title: 'Premium appearance',
      children: [
        Text(
          '$name · layered navy panels, gradient outlines and clear focus. Optional development look; current layouts and app identity stay yours.',
        ),
        SizedBox(
          height: 90,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                colors: navy
                    ? [const Color(0xFF14243C), const Color(0xFF07101F)]
                    : [const Color(0xFF142638), const Color(0xFF060D18)],
              ),
              border: Border.all(color: Color(navy ? 0xFF38BDF8 : 0xFF00D9EE)),
            ),
            child: Center(
              child: Text(
                name,
                style: const TextStyle(color: Color(0xFFE6F2FF), fontSize: 20),
              ),
            ),
          ),
        ),
        FilledButton.icon(
          key: const Key('development-appearance'),
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text('Preview $name'),
          onPressed: () async {
            final before = model.prefs.bstvTheme,
                profile = model.prefs.customizationProfiles.activeId;
            final next = developmentAppearance(before, navy: navy);
            final apply = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text('Apply $name?'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Preview only. Apply to the active appearance profile; layouts, media and branding are preserved.',
                      ),
                      const SizedBox(height: 12),
                      Theme(
                        data: MediaQuery.highContrastOf(c)
                            ? Brand.theme(Brightness.dark, high: true)
                            : next.colors.apply(
                                next.interface.apply(
                                  Brand.theme(
                                    Brightness.dark,
                                    accentOverride: Color(next.accentArgb),
                                  ),
                                ),
                              ),
                        child: Builder(
                          builder: (c) => SettingsGroup(
                            title: name,
                            children: [
                              Text(
                                'Layered panels · gradient outline',
                                style: Theme.of(c).textTheme.bodyMedium,
                              ),
                              const Text(
                                'Primary and secondary text with real theme colors.',
                              ),
                              const LinearProgressIndicator(value: .65),
                              const SizedBox(height: 8),
                              FilledButton(
                                onPressed: null,
                                child: const Text('Preview only'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Apply appearance'),
                  ),
                ],
              ),
            );
            if (apply != true || !context.mounted) return;
            try {
              if (model.prefs.customizationProfiles.activeId != profile) {
                throw StateError('Profile changed');
              }
              await model.applyBstvTheme(next);
              final applied = model.prefs.bstvTheme.encode();
              if (!context.mounted) return;
              showAppearanceNotice(context, '$name applied', () async {
                if (model.prefs.customizationProfiles.activeId != profile ||
                    model.prefs.bstvTheme.encode() != applied) {
                  return;
                }
                try {
                  await model.applyBstvTheme(before);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showPageNotice(
                      const SnackBar(
                        content: Text(
                          'Previous appearance could not be restored.',
                        ),
                      ),
                    );
                  }
                }
              });
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showPageNotice(
                  const SnackBar(
                    content: Text(
                      'Appearance could not be saved; previous settings retained.',
                    ),
                  ),
                );
              }
            }
          },
        ),
        OutlinedButton.icon(
          key: const Key('reset-factory-appearance'),
          icon: const Icon(Icons.restart_alt),
          label: const Text('Reset Appearance'),
          onPressed: () async {
            final before = model.prefs.bstvTheme;
            final profile = model.prefs.customizationProfiles.activeId;
            final accepted = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Reset Appearance?'),
                content: Text(
                  'Restore BattleStation Cinematic factory-default styling for this profile? Dashboard positions, navigation and other profiles are preserved.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Reset Appearance'),
                  ),
                ],
              ),
            );
            if (accepted != true ||
                !context.mounted ||
                model.prefs.customizationProfiles.activeId != profile) {
              return;
            }
            try {
              await model.applyBstvTheme(resetFactoryAppearance(before));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showPageNotice(
                const SnackBar(
                  content: Text(
                    'Factory appearance restored. Restore Previous Layout can undo this change.',
                  ),
                ),
              );
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showPageNotice(
                  const SnackBar(
                    content: Text('Appearance could not be saved.'),
                  ),
                );
              }
            }
          },
        ),
      ],
    );
  }
}
