import 'package:iptvmac/ui/page_notice.dart';
import 'library_actions.dart';
import 'downloads_workspace.dart';

// Explicitly simulated services; never open real provider, cloud or filesystem resources.
import 'package:flutter/material.dart';
import 'package:iptvmac/bstv/feature_models.dart';
import 'package:iptvmac/bstv/identity.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/ui/artwork.dart';
import 'package:iptvmac/ui/update_schedule_settings.dart';

import 'demo_downloads.dart';
import 'demo_session.dart';

Future<void> showDemoDetails(
  BuildContext context,
  DemoSession session,
  Item item,
) => Navigator.of(context).push<void>(
  MaterialPageRoute<void>(
    builder: (_) => _DemoDetails(session: session, item: item),
  ),
);

class _DemoDetails extends StatelessWidget {
  const _DemoDetails({required this.session, required this.item});
  final DemoSession session;
  final Item item;
  @override
  Widget build(BuildContext context) {
    final model = session.model;
    final info = model.cachedInfo(item);
    final episodes = session.episodes[item.streamId] ?? const <Episode>[];
    return Scaffold(
      appBar: AppBar(title: Text(item.name)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('FICTIONAL DEMO • No playable media'),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 150,
              height: 210,
              child: Monogram(name: item.name),
            ),
          ),
          const SizedBox(height: 12),
          Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
          if (info != null) ...[
            Text(
              '${info.genre} • ${info.year} • ${info.durationMinutes} min • Fictional rating ${info.rating}',
            ),
            Text(info.plot ?? ''),
          ],
          AnimatedBuilder(
            animation: model,
            builder: (_, _) => Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => model.toggleFavorite(item),
                  icon: Icon(
                    model.isFavorite(item)
                        ? Icons.favorite
                        : Icons.favorite_border,
                  ),
                  label: Text(
                    model.isFavorite(item) ? 'Remove favorite' : 'Add favorite',
                  ),
                ),
                const FilledButton(
                  onPressed: null,
                  child: Text('Playback disabled'),
                ),
                LibrarySaveActions(item: item),
                if (item.type == ItemType.movie) ...[
                  FilledButton(
                    onPressed: () {
                      session.simulateProgress(item);
                      ScaffoldMessenger.of(context).showPageNotice(
                        const SnackBar(
                          content: Text(
                            'Fictional continue-watching position saved.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Simulate watching'),
                  ),
                  FilledButton(
                    onPressed: () {
                      session.transfers.start(item.name);
                      ScaffoldMessenger.of(context).showPageNotice(
                        const SnackBar(
                          content: Text(
                            'Simulated download started. No file is written.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Simulate download'),
                  ),
                ],
              ],
            ),
          ),
          for (final season in episodes.map((e) => e.season).toSet()) ...[
            Text(
              'Season $season',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final episode in episodes.where((e) => e.season == season))
              Card(
                child: ListTile(
                  title: Text('Episode ${episode.number} — ${episode.title}'),
                  subtitle: const Text('Fictional episode • Playback disabled'),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Simulate episode activity',
                    onSelected: (value) {
                      if (value == 'watch') {
                        session.simulateProgress(item, episode);
                      }
                      if (value == 'download') {
                        session.transfers.start(
                          '${item.name} S${episode.season}E${episode.number}',
                          type: ItemType.series,
                        );
                      }
                      ScaffoldMessenger.of(context).showPageNotice(
                        const SnackBar(
                          content: Text(
                            'Demo activity saved in this session only.',
                          ),
                        ),
                      );
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'watch',
                        child: Text('Simulate watching'),
                      ),
                      PopupMenuItem(
                        value: 'download',
                        child: Text('Simulate download'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class DemoDownloadsPage extends StatelessWidget {
  const DemoDownloadsPage({super.key, required this.session});
  final DemoSession session;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: session.transfers,
    builder: (_, _) => DownloadsWorkspace(
      demo: true,
      summary: const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'Simulated transfers only. No network requests, permissions or files.',
        ),
      ),
      samples: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item
              in session.titles.where((i) => i.type == ItemType.movie).take(4))
            OutlinedButton(
              onPressed: () => session.transfers.start(item.name),
              child: Text('Download ${item.name}'),
            ),
        ],
      ),
      entries: [
        for (final entry in session.transfers.entries)
          TransferWorkspaceEntry(
            id: entry.title,
            title: entry.title,
            type: entry.type,
            status: switch (entry.state) {
              DemoTransferState.cancelled => 'canceled',
              _ => entry.state.name,
            },
            builder: (_) => TransferCard(
              title: Text(entry.title),
              status: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${entry.state.name} · ${(entry.progress * 100).round()}% · Simulated',
                  ),
                  LinearProgressIndicator(value: entry.progress),
                ],
              ),
              actions: [
                if (entry.state == DemoTransferState.running)
                  TextButton(
                    onPressed: () => session.transfers.pause(entry),
                    child: const Text('Pause'),
                  ),
                if (entry.state == DemoTransferState.paused)
                  TextButton(
                    onPressed: () => session.transfers.resume(entry),
                    child: const Text('Resume'),
                  ),
                if (entry.state == DemoTransferState.cancelled)
                  TextButton(
                    onPressed: () =>
                        session.transfers.start(entry.title, type: entry.type),
                    child: const Text('Retry'),
                  ),
                if (entry.state == DemoTransferState.running ||
                    entry.state == DemoTransferState.paused)
                  TextButton(
                    onPressed: () => session.transfers.cancel(entry),
                    child: const Text('Cancel'),
                  ),
                if (entry.state == DemoTransferState.done ||
                    entry.state == DemoTransferState.cancelled)
                  TextButton(
                    onPressed: () => session.transfers.remove(entry),
                    child: const Text('Remove demo entry'),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

class DemoSettingsPage extends StatelessWidget {
  const DemoSettingsPage({
    super.key,
    required this.session,
    this.onOpenAppearance,
  });
  final VoidCallback? onOpenAppearance;
  final DemoSession session;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      session,
      session.model,
      session.unlocks,
      session.model.updater,
    ]),
    builder: (_, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const Text(
          'All settings below are confined to this temporary demo session.',
        ),
        if (onOpenAppearance != null)
          ListTile(
            key: const Key('demo-open-appearance'),
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance & Density'),
            onTap: onOpenAppearance,
          ),
        const ListTile(
          leading: Icon(Icons.account_circle_outlined),
          title: Text('Fictional demo library'),
          subtitle: Text(
            'No IPTV provider or credentials. Exit Demo to add your own source.',
          ),
        ),
        SwitchListTile(
          title: const Text('Sort favorites A–Z'),
          value: session.model.prefs.favoritesSortAZ,
          onChanged: session.model.setFavoritesSortAZ,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'About & Updates',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  'Version ${session.model.updater.installed?.semantic ?? 'Unavailable'} '
                  '• Build ${session.model.updater.installed?.build ?? 'Unavailable'} '
                  '• Simulation only',
                ),
                Text(session.updateResult),
                FilledButton(
                  onPressed: session.checkUpdates,
                  child: const Text('Check for Updates (simulate)'),
                ),
                SwitchListTile(
                  title: const Text('Check on startup'),
                  value: session.model.updater.automatic,
                  onChanged: (v) =>
                      session.model.updater.preference('automatic', v),
                ),
                SwitchListTile(
                  title: const Text('Scheduled checks'),
                  value: session.model.updater.scheduled,
                  onChanged: (v) =>
                      session.model.updater.preference('scheduled', v),
                ),
                SwitchListTile(
                  title: const Text('Notifications'),
                  value: session.model.updater.notifications,
                  onChanged: (v) =>
                      session.model.updater.preference('notifications', v),
                ),
                UpdateScheduleSettings(manager: session.model.updater),
              ],
            ),
          ),
        ),
        const ListTile(
          leading: Icon(Icons.storage),
          title: Text('Storage Locations'),
          subtitle: Text(
            'Demo movies, series and supported recordings use simulated destinations. No permissions or disk writes.',
          ),
        ),
        const ListTile(
          leading: Icon(Icons.privacy_tip_outlined),
          title: Text('Privacy and Network Activity'),
          subtitle: Text(
            'No provider, cloud or update network requests. No real viewing history or credentials.',
          ),
        ),
        ListTile(
          leading: const Icon(Icons.emoji_events_outlined),
          title: const Text('Try an Easter egg reward'),
          subtitle: const Text(
            'Unlocks a demo-only reward so you can explore Settings â†’ Unlockables.',
          ),
          onTap: () async {
            await session.unlocks.unlock('logo');
            if (context.mounted) {
              ScaffoldMessenger.of(context).showPageNotice(
                const SnackBar(
                  content: Text(
                    'Demo reward unlocked. Real unlock progress is unchanged.',
                  ),
                ),
              );
            }
          },
        ),
        Text(BstvIdentity.name, style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'An IPTV player; does not include real content or subscriptions.',
        ),
      ],
    ),
  );
}

class DemoCloudPage extends StatelessWidget {
  const DemoCloudPage({super.key, required this.session});
  final DemoSession session;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: session,
    builder: (_, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Cloud Sync', style: Theme.of(context).textTheme.headlineSmall),
        const Text(
          'SIMULATION • No Firebase connection, credentials, account creation or remote data.',
        ),
        if (!session.cloudSignedIn)
          FilledButton(
            onPressed: () => session.signIn(true),
            child: const Text('Sign in to sample cloud account'),
          )
        else ...[
          const ListTile(
            title: Text('Demo account'),
            subtitle: Text('Temporary simulated session'),
          ),
          Text('${session.backups.length} / 5 sample backup slots used'),
          FilledButton(
            onPressed: session.backups.length < 5 ? session.backup : null,
            child: const Text('Create sample appearance backup'),
          ),
          for (final entry in session.backups.entries)
            Card(
              child: ListTile(
                title: Text(entry.key),
                subtitle: const Text('Theme only • No IPTV data'),
                trailing: Wrap(
                  children: [
                    TextButton(
                      onPressed: () async {
                        await session.model.applyBstvTheme(entry.value);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showPageNotice(
                            const SnackBar(
                              content: Text('Sample appearance restored.'),
                            ),
                          );
                        }
                      },
                      child: const Text('Restore'),
                    ),
                    IconButton(
                      onPressed: () => session.deleteBackup(entry.key),
                      tooltip: 'Delete sample backup',
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
          const ListTile(
            title: Text('Device pairing'),
            subtitle: Text(
              'Real QR pairing is not connected in this build. No pairing code or remote transfer is generated in Demo Mode.',
            ),
          ),
          TextButton(
            onPressed: () => session.signIn(false),
            child: const Text('Sign out'),
          ),
        ],
      ],
    ),
  );
}

class DemoGuidePage extends StatelessWidget {
  const DemoGuidePage({super.key, required this.session});
  final DemoSession session;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text('TV Guide', style: Theme.of(context).textTheme.headlineSmall),
      const Text(
        'FICTIONAL programme schedule. No live broadcast or recording connection.',
      ),
      for (final item in session.titles.where(
        (i) => i.type == ItemType.live,
      )) ...[
        Text(item.name, style: Theme.of(context).textTheme.titleMedium),
        for (final (_, programme) in session.guide.where(
          (pair) => pair.$1.id == item.id,
        ))
          Card(
            child: ListTile(
              title: Text(programme.title),
              subtitle: Text(
                '${TimeOfDay.fromDateTime(programme.start.toLocal()).format(context)} – ${TimeOfDay.fromDateTime(programme.end.toLocal()).format(context)}',
              ),
              trailing: IconButton(
                tooltip: 'Simulate scheduling a recording',
                icon: const Icon(Icons.event_available),
                onPressed: () {
                  session.schedule(item, programme);
                  ScaffoldMessenger.of(context).showPageNotice(
                    const SnackBar(
                      content: Text('Fictional DVR recording scheduled.'),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    ],
  );
}

class DemoDvrPage extends StatelessWidget {
  const DemoDvrPage({super.key, required this.session});
  final DemoSession session;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: session,
    builder: (_, _) => ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('DVR', style: Theme.of(context).textTheme.headlineSmall),
        const Text(
          'Simulated recordings only. No media or disk files are created.',
        ),
        if (session.guide.isNotEmpty)
          FilledButton(
            onPressed: () {
              final (item, programme) = session.guide.first;
              session.schedule(item, programme);
            },
            child: const Text('Schedule sample recording'),
          ),
        for (final job in session.featureStore.jobs)
          Card(
            child: ListTile(
              title: Text(job.title),
              subtitle: Text('${job.channelName} • ${job.state.name}'),
              trailing: Wrap(
                children: [
                  if (job.state == RecordingState.scheduled)
                    TextButton(
                      onPressed: () => session.setRecordingState(
                        job,
                        RecordingState.recording,
                      ),
                      child: const Text('Simulate start'),
                    ),
                  if (job.state == RecordingState.recording)
                    TextButton(
                      onPressed: () => session.setRecordingState(
                        job,
                        RecordingState.completed,
                      ),
                      child: const Text('Simulate finish'),
                    ),
                  if (!job.terminal)
                    TextButton(
                      onPressed: () => session.setRecordingState(
                        job,
                        RecordingState.cancelled,
                      ),
                      child: const Text('Cancel'),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
