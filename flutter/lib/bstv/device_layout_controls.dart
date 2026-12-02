import 'package:iptvmac/ui/page_notice.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';

/// Uses the current model's local preference store, including isolated demos.
class DeviceLayoutControls extends StatefulWidget {
  const DeviceLayoutControls({super.key});
  @override
  State<DeviceLayoutControls> createState() => _DeviceLayoutControlsState();
}

class _DeviceLayoutControlsState extends State<DeviceLayoutControls> {
  bool saving = false;
  Future<void> change(LibraryModel model, DeviceLayoutProfile? profile) async {
    setState(() => saving = true);
    try {
      await model.applyDeviceLayout(profile);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showPageNotice(
          const SnackBar(content: Text('Could not save device layout.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    final prefs = model.prefs;
    final width = MediaQuery.sizeOf(context).shortestSide;
    final automatic = prefs.automaticLayout(width);
    final effective = prefs.effectiveLayout(width);
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: const Key('device-layout-profile'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Detected device: ${automatic.label}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Active layout: ${effective.label} • ${prefs.layoutOverride == null ? 'Automatic' : 'Manual'}',
            ),
            const SizedBox(height: 12),
            const Text('Choose a device layout'),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760
                    ? 3
                    : constraints.maxWidth >= 420
                    ? 2
                    : 1;
                final tileWidth =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final profile in <DeviceLayoutProfile?>[
                      null,
                      ...DeviceLayoutProfile.values,
                    ])
                      SizedBox(
                        width: tileWidth,
                        child: Semantics(
                          selected: prefs.layoutOverride == profile,
                          button: true,
                          child: OutlinedButton(
                            key: ValueKey(
                              'layout-profile-${profile?.name ?? 'automatic'}',
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.all(16),
                              minimumSize: const Size(48, 112),
                              foregroundColor: colors.onSurface,
                              backgroundColor: prefs.layoutOverride == profile
                                  ? colors.secondaryContainer
                                  : colors.surfaceContainerHigh,
                              side: BorderSide(
                                color: prefs.layoutOverride == profile
                                    ? colors.primary
                                    : colors.outlineVariant,
                                width: prefs.layoutOverride == profile ? 2 : 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: saving
                                ? null
                                : () {
                                    if (prefs.layoutOverride != profile) {
                                      change(model, profile);
                                    }
                                  },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    switch (profile) {
                                      null => const Icon(Icons.auto_awesome),
                                      DeviceLayoutProfile.phone => const Icon(
                                        Icons.smartphone,
                                      ),
                                      DeviceLayoutProfile.tablet => const Icon(
                                        Icons.tablet_android,
                                      ),
                                      DeviceLayoutProfile.desktop => const Icon(
                                        Icons.desktop_windows,
                                      ),
                                      DeviceLayoutProfile.television =>
                                        const Icon(Icons.tv),
                                    },
                                    const Spacer(),
                                    if (prefs.layoutOverride == profile)
                                      Icon(
                                        Icons.check_circle,
                                        color: colors.primary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  profile?.label ?? 'Automatic (recommended)',
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  switch (profile) {
                                    null => 'Match the detected device',
                                    DeviceLayoutProfile.phone =>
                                      'Compact touch layout',
                                    DeviceLayoutProfile.tablet =>
                                      'Larger touch layout',
                                    DeviceLayoutProfile.desktop =>
                                      'Mouse and keyboard layout',
                                    DeviceLayoutProfile.television =>
                                      'Remote-friendly layout',
                                  },
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            if (saving) const LinearProgressIndicator(),
            OutlinedButton.icon(
              onPressed: saving || prefs.layoutOverride == null
                  ? null
                  : () => change(model, null),
              icon: const Icon(Icons.restore),
              label: const Text('Restore automatic detection'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Device layout controls geometry and input density. Appearance profiles, colors and themes remain unchanged. Legacy device appearances are recovered as named profiles. Accounts, playback capabilities and update packages are unaffected.',
            ),
            if (isTelevision)
              const Text(
                'Remote-safe navigation stays enabled on this television.',
              ),
            const Text(
              'Use Reset Theme in Share & Restore to reset the selected profile.',
            ),
          ],
        ),
      ),
    );
  }
}
