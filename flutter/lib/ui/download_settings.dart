import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/downloads/downloads_model.dart';

import 'downloads_screen.dart';
import 'section_workspace.dart';
import 'settings_group.dart';

/// Compact Settings overview over the existing transfer/storage models.
class DownloadSettings extends StatelessWidget {
  const DownloadSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadsModel>();
    final model = context.watch<LibraryModel>();
    final storage = downloads.storage;
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Downloads & Storage',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Manage transfers and choose destinations for new movies and episodes.',
              ),
              const SizedBox(height: 20),
              SettingsGroupGrid(
                children: [
                  SettingsGroup(
                    title: 'Download manager',
                    children: [
                      Text(
                        downloads.enabled
                            ? '${downloads.activeCount} active · ${downloads.entries.length} total transfers'
                            : 'Downloads are unavailable in this host.',
                      ),
                      if (downloads.hasDone)
                        Text(
                          '${formatBytes(downloads.doneBytes)} in available completed files',
                        ),
                      const Text(
                        'Progress and supported pause, resume, cancel and removal actions are available in the manager.',
                      ),
                      FilledButton.icon(
                        key: const Key('downloads-tile'),
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Open Downloads manager'),
                        onPressed: !downloads.enabled
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const DownloadsScreen(embedded: true),
                                ),
                              ),
                      ),
                    ],
                  ),
                  SettingsGroup(
                    title: 'Storage locations',
                    children: [
                      const Text(
                        'Applies to new downloads. Existing files stay where they are.',
                      ),
                      if (storage != null) ...[
                        const Text('Movies'),
                        SelectableText(storage.destination(false)),
                        const Text('Series'),
                        SelectableText(storage.destination(true)),
                      ] else
                        const Text(
                          'Open Storage Locations to review availability in this host.',
                        ),
                      OutlinedButton.icon(
                        key: const Key('storage-locations-card'),
                        icon: const Icon(Icons.folder_open_outlined),
                        label: const Text('Open Storage Locations'),
                        onPressed: () =>
                            SectionWorkspace.open(context, 'storage-locations'),
                      ),
                    ],
                  ),
                  SettingsGroup(
                    title: 'Download preferences',
                    children: [
                      SwitchListTile(
                        key: const Key('downloads-newest-first'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Newest first'),
                        value: model.prefs.downloadsNewestFirst,
                        onChanged: model.setDownloadsNewestFirst,
                      ),
                      const Text(
                        'Display new transfers above older ones. Queue priority and existing files stay unchanged.',
                      ),
                    ],
                  ),
                ],
              ),
              if (downloads.storageError != null) ...[
                const SizedBox(height: 16),
                Text(
                  downloads.storageError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
