import 'package:iptvmac/ui/tv.dart';
import 'package:flutter/material.dart';
import 'package:iptvmac/core/models.dart';

import 'section_workspace.dart';

/// Shared presentation for real engine entries and explicitly simulated Demo data.
/// Neither the navigation nor the card owns files, storage or transfer operations.
class TransferWorkspaceEntry {
  const TransferWorkspaceEntry({
    required this.id,
    required this.title,
    required this.type,
    required this.status,
    required this.builder,
  });
  final String id, title, status;
  final ItemType type;
  final WidgetBuilder builder;
}

class DownloadsWorkspace extends StatelessWidget {
  const DownloadsWorkspace({
    super.key,
    required this.entries,
    this.summary,
    this.samples,
    this.footer,
    this.emptyTitle,
    this.emptyHint,
    this.demo = false,
  });
  final List<TransferWorkspaceEntry> entries;
  final Widget? summary, samples, footer;
  final String? emptyTitle, emptyHint;
  final bool demo;
  @override
  Widget build(BuildContext context) {
    final visibleEntries = entries
        .where((e) => e.type != ItemType.live)
        .toList();
    final sections =
        <(String, String, IconData, bool Function(TransferWorkspaceEntry))>[
          ('overview', 'Overview', Icons.download_outlined, (_) => true),
          (
            'active',
            'Active',
            Icons.downloading,
            (e) => e.status == 'running' || e.status == 'paused',
          ),
          ('queued', 'Queued', Icons.queue, (e) => e.status == 'queued'),
          (
            'completed',
            'Completed',
            Icons.download_done,
            (e) => e.status == 'done',
          ),
          (
            'failed',
            'Failed',
            Icons.error_outline,
            (e) => e.status == 'failed',
          ),
          (
            'movies',
            'Movies',
            Icons.movie_outlined,
            (e) => e.type == ItemType.movie,
          ),
          (
            'series',
            'Series',
            Icons.video_library_outlined,
            (e) => e.type == ItemType.series,
          ),
        ];
    return SectionWorkspace(
      activeOnly: true,
      sections: [
        for (final (id, label, icon, include) in sections)
          WorkspaceSection(
            id: id,
            label: label,
            icon: Badge(
              isLabelVisible: visibleEntries.any(include),
              label: Text('${visibleEntries.where(include).length}'),
              child: Icon(icon),
            ),
            description:
                '${visibleEntries.where(include).length} ${demo ? 'simulated ' : ''}transfers. ${id == 'active' ? 'Includes paused transfers; actions depend on engine support.' : ''}',
            builder: (_) {
              final selected = visibleEntries.where(include).toList();
              return ListView.builder(
                scrollCacheExtent: tvCache(1600),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: selected.length + 2,
                itemBuilder: (context, index) {
                  if (index == selected.length + 1) {
                    return id == 'overview' && footer != null
                        ? footer!
                        : const SizedBox.shrink();
                  }
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (id == 'overview' && summary != null) summary!,
                        if (id == 'overview' && samples != null) samples!,
                        if (selected.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: id == 'overview' && emptyTitle != null
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        emptyTitle!,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      if (emptyHint != null) Text(emptyHint!),
                                    ],
                                  )
                                : Text(
                                    'No ${label.toLowerCase()} ${demo ? 'simulated ' : ''}downloads. ${demo ? 'Use a sample transfer; no files are written.' : 'Add an available movie or episode from its details.'}',
                                  ),
                          ),
                      ],
                    );
                  }
                  final entry = selected[index - 1];
                  return KeyedSubtree(
                    key: ValueKey('transfer-${entry.id}'),
                    child: Builder(builder: entry.builder),
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

class TransferCard extends StatelessWidget {
  const TransferCard({
    super.key,
    required this.title,
    required this.status,
    required this.actions,
    this.onTap,
  });
  final Widget title, status;
  final List<Widget> actions;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, c) {
            final text = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 6), status],
            );
            if (c.maxWidth < 500) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  text,
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 4,
                    children: actions,
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: 12),
                Wrap(spacing: 4, children: actions),
              ],
            );
          },
        ),
      ),
    ),
  );
}
