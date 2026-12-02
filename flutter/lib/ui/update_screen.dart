import 'update_schedule_settings.dart';
import 'tv.dart';
import 'bstv_release_notes.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iptvmac/app/device.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/app/update_manager.dart';
import 'package:iptvmac/bstv/identity.dart';

void openUpdates(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const UpdateScreen()));

class ReleaseUpdateBanner extends StatelessWidget {
  const ReleaseUpdateBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final manager = context.watch<LibraryModel>().updater;
    if (!manager.showNotification) return const SizedBox.shrink();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => manager.markNotificationShown(),
    );
    final release = manager.release!;
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Image.asset('assets/icon/icon.png', width: 32, height: 32),
            Text(
              '${BstvIdentity.name}: ${release.version.semantic} · Build ${release.version.build} available',
            ),
            FilledButton(
              onPressed: () => openUpdates(context),
              child: Text(
                manager.phase == UpdatePhase.ready
                    ? 'Restart Now'
                    : 'Update Now',
              ),
            ),
            TextButton(
              onPressed: () => openUpdates(context),
              child: const Text('View Release Notes'),
            ),
            TextButton(
              onPressed: manager.remindLater,
              child: const Text('Remind Me Later'),
            ),
            TextButton(
              onPressed: manager.skip,
              child: const Text('Skip This Version'),
            ),
          ],
        ),
      ),
    );
  }
}

class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key});

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  final _checkFocus = FocusNode(debugLabel: 'Check for Updates');
  final _updateFocus = FocusNode(debugLabel: 'Update Now');
  final _cancelFocus = FocusNode(debugLabel: 'Cancel Download');

  @override
  void dispose() {
    _checkFocus.dispose();
    _updateFocus.dispose();
    _cancelFocus.dispose();
    super.dispose();
  }

  bool get _current => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  // Focus only after the new controls have been laid out. Never take focus
  // away from a different route or an installation approval dialog.
  void _focusAfterLayout(FocusNode node) {
    if (!isTelevision || !_current) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current) return;
      final target = node.context;
      if (target == null || !target.mounted || !node.canRequestFocus) return;
      node.requestFocus();
      Scrollable.ensureVisible(
        target,
        alignment: .25,
        duration: const Duration(milliseconds: 120),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _check(UpdateManager manager) async {
    await manager.check(manual: true);
    if (_current && !manager.busy) {
      _focusAfterLayout(manager.newer ? _updateFocus : _checkFocus);
    }
  }

  Future<void> _download(UpdateManager manager, {required bool install}) async {
    if (!install || manager.phase != UpdatePhase.ready) {
      final pending = manager.download();
      if (manager.phase == UpdatePhase.downloading) {
        _focusAfterLayout(_cancelFocus);
      }
      await pending;
    }
    if (!mounted || !_current) return;
    if (!install || !manager.newer || manager.phase != UpdatePhase.ready) {
      _focusAfterLayout(manager.newer ? _updateFocus : _checkFocus);
      return;
    }
    var resetAppearance = false;
    final approval = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          constraints: const BoxConstraints(maxWidth: 520),
          title: Text(
            manager.platform == 'linux'
                ? 'Open package installer?'
                : 'Update ready to install',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                manager.platform == 'linux'
                    ? 'The DEB download has been verified. Open the system graphical package installer, then close this application before confirming Install. Authenticate only in the system installer. This does not run privileged commands or reset your appearance.'
                    : 'The update has been downloaded and verified. '
                          'Restart now to apply it, or keep using ${BstvIdentity.name} '
                          'and install later. Playback and active tasks will be '
                          'prepared for installation. Windows installers may be unsigned; '
                          'Android requires system installation approval.',
              ),
              const SizedBox(height: 12),
              if (manager.platform != 'linux')
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Apply new factory appearance'),
                  subtitle: const Text(
                    'Optional. Reset colors, themes, layouts and appearance profiles '
                    'only after the selected update is installed. Your previous '
                    'appearance will be backed up. IPTV accounts, watchlists, '
                    'history, downloads and recordings are preserved.',
                  ),
                  value: resetAppearance,
                  onChanged: (value) =>
                      setDialogState(() => resetAppearance = value ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(
              autofocus: isTelevision,
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(
                manager.platform == 'linux' ? 'Later' : 'Restart Later',
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                manager.platform == 'linux'
                    ? 'Open Package Installer'
                    : 'Restart Now',
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (approval == true) {
      await manager.install(approved: true, resetAppearance: resetAppearance);
    }
    if (_current && !manager.busy) {
      _focusAfterLayout(manager.newer ? _updateFocus : _checkFocus);
    }
  }

  // A vertical action stack gives the D-pad a continuous path on televisions.
  // Phones and desktops retain their compact wrapping button layout.
  Widget _actions(List<Widget> children) => isTelevision
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final child in children)
              Padding(padding: const EdgeInsets.only(bottom: 4), child: child),
          ],
        )
      : Wrap(spacing: 12, runSpacing: 4, children: children);

  String size(int value) => '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    final m = model.updater;
    return AnimatedBuilder(
      animation: m,
      builder: (context, _) {
        final r = m.release, metrics = m.metrics;
        final children = <Widget>[
          Row(
            children: [
              Image.asset('assets/icon/icon.png', height: 60, width: 60),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  BstvIdentity.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Installed: ${m.installed?.semantic ?? 'Unavailable'} · Build ${m.installed?.build ?? 'Unavailable'} · ${m.platform}',
          ),
          if (m.simulationOnly)
            const Text(
              'Demo Mode: update checks are simulated; no updates are downloaded or installed.',
            ),
          Text(
            'Current release: ${bstvReleaseNotesFor(m.installed?.core ?? '').name}',
          ),
          if (m.simulationOnly)
            Text(
              'Last simulated check: ${m.lastAttempt?.toLocal().toString() ?? 'Not checked yet'}',
            )
          else
            Text(
              'Last successful check: ${m.lastSuccess?.toLocal().toString() ?? 'Not checked this session'}',
            ),
          const SizedBox(height: 8),
          Text(m.status, key: const Key('update-status')),
          if (!m.simulationOnly && model.updateAppearance.hasBackup)
            OutlinedButton.icon(
              icon: const Icon(Icons.restore),
              label: const Text('Restore pre-update appearance'),
              onPressed: m.busy
                  ? null
                  : () async {
                      final model = context.read<LibraryModel>();
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                          title: const Text('Restore previous appearance?'),
                          content: const Text(
                            'This replaces your current appearance profiles and device layout with the saved pre-update appearance. Other app data is not changed.',
                          ),
                          actions: [
                            TextButton(
                              autofocus: isTelevision,
                              onPressed: () => Navigator.pop(dialog, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(dialog, true),
                              child: const Text('Restore'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !context.mounted) return;
                      var message = 'Previous appearance restored.';
                      try {
                        await model.restoreUpdateAppearance();
                      } catch (_) {
                        message = 'Appearance could not be restored. The backup was retained.';
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(message)));
                      }
                    },
            ),
          _actions([
            FilledButton(
              focusNode: _checkFocus,
              autofocus: true,
              onPressed: m.busy ? null : () => _check(m),
              child: const Text('Check for Updates'),
            ),
          ]),
          if (r != null) ...[
            const Divider(),
            Text(
              '${r.version.semantic} · Build ${r.version.build}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(r.name),
            Text(
              'Published ${r.published.toLocal()} · ${size(r.package.size)}${r.beta ? ' · Beta/prerelease' : ''}',
            ),
            const SizedBox(height: 8),
            // Keep the primary action before any long release notes.
            if (m.newer)
              _actions([
                FilledButton(
                  focusNode: _updateFocus,
                  onPressed: m.busy ? null : () => _download(m, install: true),
                  child: Text(
                    m.phase == UpdatePhase.ready
                        ? (m.platform == 'linux'
                              ? 'Open Package Installer'
                              : 'Install Verified Update')
                        : 'Update Now',
                  ),
                ),
                OutlinedButton(
                  onPressed: m.busy ? null : () => _download(m, install: false),
                  child: Text(
                    m.phase == UpdatePhase.failed
                        ? 'Retry Download'
                        : m.platform == 'linux'
                        ? 'Download DEB'
                        : 'Download Only',
                  ),
                ),
                TextButton(
                  onPressed: m.remindLater,
                  child: const Text('Remind Me Later'),
                ),
                TextButton(
                  onPressed: m.skip,
                  child: const Text('Skip This Version'),
                ),
              ]),
          ],
          if (m.phase == UpdatePhase.downloading) ...[
            LinearProgressIndicator(value: metrics?.fraction),
            Text(
              metrics == null
                  ? 'Preparing download…'
                  : '${(metrics.fraction * 100).toStringAsFixed(1)}% · ${size(metrics.bytes)} / ${size(metrics.total)} · ${size(metrics.bytesPerSecond.round())}/s · ETA ${metrics.remaining?.inSeconds ?? 0}s',
            ),
            _actions([
              TextButton(
                focusNode: _cancelFocus,
                onPressed: m.cancel,
                child: const Text('Cancel Download'),
              ),
            ]),
          ],
          _actions([
            TextButton(
              onPressed: () {
                if (m.simulationOnly) {
                  showDialog<void>(
                    context: context,
                    builder: (dialog) => AlertDialog(
                      title: const Text('Demo Mode'),
                      content: const Text(
                        'Exit Demo Mode to open the real GitHub releases page. No external connection was made.',
                      ),
                      actions: [
                        TextButton(
                          autofocus: isTelevision,
                          onPressed: () => Navigator.pop(dialog),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  );
                } else {
                  launchUrl(
                    m.client.identity.releases,
                    mode: LaunchMode.externalApplication,
                  );
                }
              },
              child: const Text('View GitHub Releases'),
            ),
            TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _UpdateChangelogDialog(
                  notes:
                      r?.notes ??
                      bstvReleaseNotesFor(m.installed?.core ?? '2.5.0').changes
                          .join('\n'),
                ),
              ),
              child: const Text('View Changelog'),
            ),
          ]),
          if (m.platform == 'linux')
            Text(
              m.verifiedFile == null
                  ? 'Linux updates use verified amd64 DEBs. Installation is handled by your system graphical package installer, with authentication when required.'
                  : 'Verified DEB: ${m.verifiedFile!.path}\nOpen the verified file in your system Package Installer if automatic handoff is unavailable. Close this application before confirming Install; do not uninstall it or clear user data.',
            ),
          if (r != null && !isTelevision)
            ReleaseNotesText(
              r.notes.isEmpty ? 'No release notes were provided.' : r.notes,
            ),
          const Divider(),
          SwitchListTile(
            title: const Text('Check automatically'),
            subtitle: const Text(
              'Check at startup (Recommended). Disabling automatic checks may cause important updates to be missed.',
            ),
            value: m.automatic,
            onChanged: (v) => m.preference('automatic', v),
          ),
          SwitchListTile(
            title: const Text('Scheduled update checks'),
            subtitle: const Text(
              'Optional periodic checks while the application is running. Disabled by default.',
            ),
            value: m.scheduled,
            onChanged: (v) => m.preference('scheduled', v),
          ),
          SwitchListTile(
            title: const Text('Update notifications'),
            subtitle: Text(
              m.notifications ? 'Recommended' : 'Not recommended: important update notifications may be missed.',
            ),
            value: m.notifications,
            onChanged: (v) => m.preference('notifications', v),
          ),
          if (m.platform == 'windows')
            SwitchListTile(
              title: const Text('Reopen after a successful Windows update'),
              value: m.restart,
              onChanged: (v) => m.preference('restart', v),
            ),
          if (m.scheduled && m.scheduleMode == 'interval')
            ListTile(
              title: const Text('Check frequency'),
              trailing: DropdownButton<int>(
                value: m.frequency,
                items: [
                  for (final h in List<int>.generate(24, (i) => i + 1))
                    DropdownMenuItem(value: h, child: Text('$h hours')),
                ],
                onChanged: (v) {
                  if (v != null) m.preference('hours', v);
                },
              ),
            ),
          UpdateScheduleSettings(manager: m),
          SwitchListTile(
            title: const Text('Include beta/prerelease updates'),
            subtitle: const Text('Prereleases can contain unfinished changes.'),
            value: m.beta,
            onChanged: m.busy ? null : (v) => m.preference('beta', v),
          ),
          const SizedBox(height: 12),
          Text(
            m.simulationOnly
                ? 'All update preferences are temporary Demo settings. No automatic or scheduled network checks run.'
                : 'Checks use public GitHub release metadata without an access token or IPTV account details. An empty release repository does not affect playback.',
          ),
        ];
        return TvFrame(
          child: Scaffold(
            appBar: AppBar(title: const Text('About & Updates')),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                // The TV settings page is bounded. Build all focus stops so
                // directional traversal can reach controls outside the viewport.
                child: isTelevision
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(20),
                        children: children,
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UpdateChangelogDialog extends StatefulWidget {
  const _UpdateChangelogDialog({required this.notes});
  final String notes;

  @override
  State<_UpdateChangelogDialog> createState() => _UpdateChangelogDialogState();
}

class _UpdateChangelogDialogState extends State<_UpdateChangelogDialog> {
  final _scroll = ScrollController();

  void _move(double direction) {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    _scroll.animateTo(
      (p.pixels + direction * p.viewportDimension * .65)
          .clamp(p.minScrollExtent, p.maxScrollExtent)
          .toDouble(),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dialog = AlertDialog(
      constraints: const BoxConstraints(maxWidth: 720),
      title: const Text('Changelog'),
      content: SingleChildScrollView(
        controller: _scroll,
        child: ReleaseNotesText(
          widget.notes.isEmpty
              ? 'No release notes were provided.'
              : widget.notes,
        ),
      ),
      actions: [
        if (isTelevision) const Text('Up / Down to scroll · Select to close'),
        TextButton(
          autofocus: isTelevision,
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
    return isTelevision
        ? CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-1),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(1),
            },
            child: dialog,
          )
        : dialog;
  }
}

/// Render the common release-note headings and bullets without loading remote
/// images, HTML or links from release metadata.
class ReleaseNotesText extends StatelessWidget {
  const ReleaseNotesText(this.notes, {super.key});
  final String notes;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final spans = <TextSpan>[];
    for (final line in notes.split('\n')) {
      final heading = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
      if (heading != null) {
        spans.add(
          TextSpan(
            text: '${heading[2]}\n',
            style:
                (heading[1]!.length == 1 ? theme.titleLarge : theme.titleMedium)
                    ?.copyWith(fontWeight: FontWeight.bold),
          ),
        );
      } else {
        spans.add(
          TextSpan(text: '${line.replaceFirst(RegExp(r'^[-*]\s+'), '• ')}\n'),
        );
      }
    }
    final content = TextSpan(style: theme.bodyMedium, children: spans);
    // SelectableText installs a text-selection focus stop. On a D-pad-only
    // device the changelog is read-only and must not consume directional input.
    return isTelevision ? Text.rich(content) : SelectableText.rich(content);
  }
}
