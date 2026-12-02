import 'package:iptvmac/bstv/premium_surface.dart';

import 'settings_group.dart';

import 'package:file_picker/file_picker.dart';
import 'package:iptvmac/bstv/core_services.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/downloads/download_storage.dart';
import 'package:iptvmac/downloads/downloads_model.dart';

class DownloadStorageScreen extends StatefulWidget {
  const DownloadStorageScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<DownloadStorageScreen> createState() => _DownloadStorageScreenState();
}

class _DownloadStorageScreenState extends State<DownloadStorageScreen> {
  final status = <bool, String>{};
  bool busy = false;
  Future<void> work(
    bool episode,
    Future<void> Function(DownloadStorage) action,
  ) async {
    final storage = context.read<DownloadsModel>().storage;
    if (storage == null) return;
    setState(() => busy = true);
    try {
      await action(storage);
      final info = await storage.validate(storage.destination(episode));
      status[episode] =
          'Available · write permission confirmed · ${info.freeBytes == null ? 'capacity not reported by this provider' : '${(info.freeBytes! / 1073741824).toStringAsFixed(2)} GB free'}${info.maxFileBytes == null ? '' : ' · maximum file ${(info.maxFileBytes! / 1073741824).toStringAsFixed(1)} GB'}';
    } catch (e) {
      status[episode] = e is StorageFailure ? e.message : 'Operation unavailable. Check the folder picker and storage permission.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storage = context.read<DownloadsModel>().storage;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: Text(
                (Platform.isWindows || Platform.isLinux)
                    ? 'Storage Locations'
                    : 'Download storage',
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Applies only to new downloads. Existing media stays where it is. A disconnected or invalid destination fails explicitly; downloads never silently switch drives.',
          ),
          if (storage == null)
            const Text('Storage selection is unavailable in this host.'),
          if (storage != null)
            SettingsGroupGrid(
              children: [
                for (final episode in [false, true])
                  LayeredPanel(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            episode ? 'TV series' : 'Movies',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: SelectableText(
                                storage.destination(episode),
                                key: Key('storage-path-$episode'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(status[episode] ?? 'Not checked this session'),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                key: Key('storage-choose-$episode'),
                                onPressed: busy
                                    ? null
                                    : () => work(episode, (s) async {
                                        final uri = await s.pick();
                                        if (uri != null) {
                                          await s.choose(
                                            episode,
                                            s.normalize(uri),
                                          );
                                        }
                                      }),
                                child: const Text('Choose folder'),
                              ),
                              OutlinedButton(
                                onPressed: busy
                                    ? null
                                    : () => work(episode, (_) async {}),
                                child: const Text('Validate storage'),
                              ),
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => work(
                                        episode,
                                        (s) => s.choose(episode, null),
                                      ),
                                child: const Text('Use app storage'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          if ((Platform.isWindows || Platform.isLinux))
            const _RecordingLocationCard(),
          if (Platform.isAndroid)
            const Text(
              'Android folders use persistent SAF grants when supported by the device picker. SAF downloads write directly to that folder; the current download library cannot pause/resume URI tasks. Cancel and retry remain available. Unknown capacity or filesystem limits are reported as unknown; the filesystem may reject a transfer when full or over its file-size limit.',
            ),
          if ((Platform.isWindows || Platform.isLinux))
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Choose an existing folder on a local or connected drive. Keep the drive connected while writing. Previously saved media is not moved or deleted.',
              ),
            ),
        ],
      ),
    );
  }
}

class _RecordingLocationCard extends StatefulWidget {
  const _RecordingLocationCard();
  @override
  State<_RecordingLocationCard> createState() => _RecordingLocationCardState();
}

class _RecordingLocationCardState extends State<_RecordingLocationCard> {
  bool busy = false;
  String? message;

  Future<void> choose({bool reset = false}) async {
    final dvr = context.read<CoreServices?>()?.dvr;
    if (dvr == null) return;
    setState(() => busy = true);
    try {
      final path = reset
          ? dvr.defaultDirectory
          : await FilePicker.getDirectoryPath();
      if (path == null) return;
      if (reset) await Directory(path).create(recursive: true);
      await DownloadStorage(
        config: File('unused'),
        internal: dvr.defaultDirectory,
      ).validate(path);
      dvr.directory = path;
      if (mounted) {
        setState(
          () => message = 'Folder saved. Existing recording jobs retain their assigned locations.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => message = e is StorageFailure ? e.message : 'Unable to save the recording folder. Check the drive and permissions.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dvr = context.watch<CoreServices?>()?.dvr;
    if (dvr == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DVR recordings',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(dvr.directory),
            const Text(
              'Applies to new recordings and schedules. Existing recording files and scheduled jobs are not moved.',
            ),
            if (message != null) Text(message!),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: busy ? null : () => choose(),
                  child: const Text('Choose folder'),
                ),
                TextButton(
                  onPressed: busy ? null : () => choose(reset: true),
                  child: const Text('Use app storage'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
