import 'downloads_workspace.dart';

import 'package:flutter/material.dart';

import 'download_storage_screen.dart';

import 'package:intl/intl.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/downloads/download_entry.dart';
import 'package:iptvmac/downloads/downloads_model.dart';
import 'package:iptvmac/downloads/library_downloads.dart';
import 'package:iptvmac/l10n/app_localizations.dart';
import 'package:iptvmac/ui/bidi.dart';
import 'package:iptvmac/ui/missing_strings.dart';
import 'package:iptvmac/ui/play.dart';
import 'package:iptvmac/ui/settings_screen.dart' show confirm;
import 'package:iptvmac/ui/widgets.dart';
import 'package:provider/provider.dart';

/// "1.4 GB", "230 MB": decimal units like the Mac app's byte formatter.
/// "45 seconds", "12 min", "1 h 5 min": the time left of a download, in the units the player already uses.
String etaText(AppLocalizations l, Duration d) {
  final s = d.inSeconds;
  if (s < 60) return l.unitSeconds(s < 1 ? 1 : s);
  final m = (s / 60).round();
  if (m < 60) return l.unitMinutesShort(m);
  return m % 60 == 0
      ? l.unitHoursShort(m ~/ 60)
      : '${l.unitHoursShort(m ~/ 60)} ${l.unitMinutesShort(m % 60)}';
}

String formatBytes(int bytes, [String? locale]) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble(), i = 0;
  while (v >= 1000 && i < units.length - 1) {
    v /= 1000;
    i++;
  }
  return '${NumberFormat(i == 0 ? '0' : '0.0', locale).format(v)} ${units[i]}';
}

/// The saved and saving movies and episodes: progress, pause, resume, cancel, play offline, delete.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  @override
  void initState() {
    super.initState();
    final d = context.read<DownloadsModel>();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => d.refreshFiles(),
    ); // a file may have been deleted with a file manager
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DownloadsModel>();
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final storageNote = d.storage != null
        ? 'New movie downloads: ${d.storage!.destination(false)}\nNew series downloads: ${d.storage!.destination(true)}\nChanging a destination does not move existing files.'
        : d.dir.isNotEmpty
        ? 'Download destination: ${d.dir}. Existing files stay in place.'
        : 'A download destination is unavailable in this host.';
    final newest = context.select<LibraryModel, bool>(
      (m) => m.prefs.downloadsNewestFirst,
    );
    final entries = newest ? d.entries.reversed.toList() : d.entries.toList();
    return Scaffold(
      appBar: AppBar(
        leading: widget.embedded
            ? const BackButton(key: Key('settings-downloads-back'))
            : null,
        title: Text(l.downloadsTitle),
        bottom: d.storageError == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(72),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(d.storageError!, maxLines: 4),
                ),
              ),
        actions: [
          IconButton(
            tooltip: 'Refresh storage availability',
            icon: const Icon(Icons.refresh),
            onPressed: d.refreshFiles,
          ),
          if (d.storage != null)
            IconButton(
              tooltip: 'Download storage',
              icon: const Icon(Icons.storage),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const DownloadStorageScreen(),
                ),
              ),
            ),
          if (d.hasDone)
            IconButton(
              key: const Key('delete-all'),
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: Missing.downloadsDeleteAll,
              onPressed: () async {
                if (await confirm(
                  context,
                  title: Missing.downloadsDeleteAll,
                  message: Missing.downloadsDeleteAllWarn,
                  action: l.downloadsDelete,
                )) {
                  await d.removeAllDone();
                }
              },
            ),
        ],
      ),
      body: DownloadsWorkspace(
        emptyTitle: l.downloadsEmpty,
        emptyHint: storageNote,
        summary: d.hasDone
            ? Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  Missing.downloadsTotal(formatBytes(d.doneBytes, locale)),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
              )
            : null,
        footer: entries.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  storageNote,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
        entries: [
          for (final e in entries)
            TransferWorkspaceEntry(
              id: e.id,
              title: e.title,
              type: e.type,
              status: e.status.name,
              builder: (_) => _Row(entry: e, locale: locale),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.locale});
  final DownloadEntry entry;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final d = context.read<DownloadsModel>();
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final e = entry;
    final small = t.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    final Widget status = switch (e.status) {
      DownloadStatus.done when e.missing => Text(
        Missing.downloadsFileMissing,
        style: small?.copyWith(color: cs.error),
      ),
      DownloadStatus.done => Text(
        '${l.downloadsDone} · ${formatBytes(e.bytes, locale)}',
        style: small,
      ),
      DownloadStatus.failed => Text(
        _failure(l, e),
        style: small?.copyWith(color: cs.error),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      DownloadStatus.canceled => Text(Missing.downloadsCanceled, style: small),
      DownloadStatus.queued => Text(l.downloadsQueued, style: small),
      DownloadStatus.running || DownloadStatus.paused => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressBar(
            value: e.fraction,
            track: e.status == DownloadStatus.paused
                ? cs.onSurface.withValues(alpha: 0.2)
                : null,
          ),
          const SizedBox(height: 4),
          Text(
            [
              e.total > 0
                  ? '${formatBytes(e.bytes, locale)} / ${formatBytes(e.total, locale)}'
                  : formatBytes(e.bytes, locale),
              if (e.speed > 0) '${formatBytes(e.speed.round(), locale)}/s',
              if (e.eta != null) l.downloadsEta(etaText(l, e.eta!)),
            ].join(' · '),
            style: small?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    };
    final actions = <Widget>[
      if (e.status == DownloadStatus.done && !e.missing)
        IconButton(
          key: Key('play-${e.id}'),
          icon: const Icon(Icons.play_arrow_rounded),
          tooltip: l.downloadsPlay,
          onPressed: () => _play(context),
        ),
      if (e.status == DownloadStatus.running && e.canPause)
        IconButton(
          key: Key('pause-${e.id}'),
          icon: const Icon(Icons.pause),
          tooltip: l.downloadsPause,
          onPressed: () => d.pause(e.id),
        ),
      if (e.status == DownloadStatus.paused ||
          e.status == DownloadStatus.failed ||
          e.status == DownloadStatus.canceled)
        IconButton(
          key: Key('resume-${e.id}'),
          icon: const Icon(Icons.refresh),
          tooltip: l.downloadsResume,
          onPressed: () => d.resume(e.id),
        ),
      if (e.status == DownloadStatus.done)
        IconButton(
          key: Key('delete-${e.id}'),
          icon: const Icon(Icons.delete_outline),
          tooltip: e.missing ? Missing.downloadsRemove : l.downloadsDelete,
          onPressed: () async {
            if (await confirm(
              context,
              title: e.title,
              message: e.missing
                  ? 'The file may be on disconnected storage. Reconnect it first. If available, removing this entry also deletes its file.'
                  : Missing.downloadsDeleteWarn,
              action: l.downloadsDelete,
            )) {
              await d.remove(e.id);
            }
          },
        )
      else
        IconButton(
          key: Key('cancel-${e.id}'),
          icon: const Icon(Icons.close),
          tooltip: l.downloadsCancel,
          onPressed: () => d.remove(e.id),
        ),
    ];
    return TransferCard(
      title: Text(
        e.title,
        textDirection: titleDirection(e.title),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: t.titleSmall,
      ),
      status: status,
      actions: actions,
      onTap: e.status == DownloadStatus.done && !e.missing
          ? () => _play(context)
          : null,
    );
  }

  static String _failure(AppLocalizations l, DownloadEntry e) =>
      switch (e.error) {
        'noSpace' => l.downloadsNoSpace,
        'notFound' => Missing.downloadsNotFound,
        'storage' => 'Storage unavailable or file exceeds the selected filesystem limit. Check Download storage.',
        'lost' => Missing.downloadsLost,
        _ => Missing.downloadsFailed,
      };

  void _play(BuildContext context) =>
      openPlayer(context, context.read<LibraryModel>().offlineRequest(entry));
}
