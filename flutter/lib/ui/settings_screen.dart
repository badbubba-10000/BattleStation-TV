import 'entertainment_studio.dart';

import 'package:iptvmac/ui/recovery_section.dart';
import 'package:iptvmac/ui/page_notice.dart';
import 'package:iptvmac/bstv/background_editor.dart';

import 'download_settings.dart';

import 'package:iptvmac/ui/download_storage_screen.dart';

import 'update_screen.dart';
import 'cloud_sync_screen.dart';
import 'section_workspace.dart';

import 'package:iptvmac/bstv/premium_surface.dart';

import 'settings_edit_session.dart';
import 'demo_session.dart';
import 'demo_pages.dart';

import 'dart:io' show Platform;

import 'package:iptvmac/ui/windows_startup_window_settings.dart';
import 'package:iptvmac/bstv/guided_tour.dart';

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:iptvmac/app/device.dart';
import 'package:intl/intl.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/core/backup.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/subscription_info.dart';
import 'package:iptvmac/l10n/app_localizations.dart';
import 'package:iptvmac/ui/about_screens.dart';
import 'package:iptvmac/ui/missing_strings.dart';
import 'package:iptvmac/ui/source_form.dart';
import 'package:iptvmac/ui/tv.dart';
import 'package:iptvmac/ui/demo_preview_screen.dart';
import 'package:iptvmac/bstv/customize_screen.dart';
import 'package:iptvmac/ui/widgets.dart';
import 'package:provider/provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.section,
    this.embedded = false,
    this.initialCategory,
    this.demo,
    this.editSession,
  });
  final SettingsEditSession? editSession;
  final String? section;
  final bool embedded;
  final String? initialCategory;
  final DemoSession? demo;

  List<WorkspaceSection> _sections() => [
    WorkspaceSection(
      id: 'settings-home', label: 'Quick Settings', icon: const Icon(Icons.home_outlined),
      description: 'Find settings by category or use the search field above.',
      builder: (context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Choose a category on the left, then choose a tab at the top. Changes are saved using each page’s existing controls.'),
        for (final entry in const {
          'presets': 'Change appearance preset', 'backgrounds': 'Change background',
          'colors': 'Customize colors', 'sources': 'Manage IPTV accounts',
          'metadata': 'Metadata & ratings', 'recovery': 'Backup & recovery',
          'about-updates': 'About & updates',
        }.entries)
          ListTile(title: Text(entry.value), trailing: const Icon(Icons.chevron_right),
            onTap: () => SectionWorkspace.open(context, entry.key)),
      ]),
    ),
    WorkspaceSection(
      id: 'recovery', label: 'Backup & Reset', icon: const Icon(Icons.settings_backup_restore_outlined),
      description: 'Create and restore backups or reset appearance and application data.',
      builder: (_) => const SettingsScreen(section: 'Recovery', embedded: true),
    ),
    WorkspaceSection(
      id: 'updates', label: 'Updates', icon: const Icon(Icons.system_update),
      description: 'Check for updates and manage update behavior.',
      builder: (_) => const SettingsScreen(section: 'Updates', embedded: true),
    ),
    WorkspaceSection(
      id: 'privacy', label: 'Privacy & local data', icon: const Icon(Icons.privacy_tip_outlined),
      description: 'Privacy notices, local data and service connections.',
      builder: (_) => const AboutScreen(embedded: true),
    ),
    WorkspaceSection(
      id: 'themes', label: 'Themes', icon: const Icon(Icons.brightness_6_outlined),
      description: 'Light, dark and system appearance preferences.',
      builder: (_) => const SettingsScreen(section: 'Theme mode', embedded: true),
    ),
    WorkspaceSection(id: 'collections', label: 'Collections', icon: const Icon(Icons.video_library_outlined), description: 'Manage collections in your library.', builder: (_) => const EntertainmentStudio(initialTab: 'Collections', showTabs: false)),
    WorkspaceSection(id: 'watchlists', label: 'Watchlists', icon: const Icon(Icons.video_library_outlined), description: 'Manage watchlists in your library.', builder: (_) => const EntertainmentStudio(initialTab: 'Watchlists', showTabs: false)),
    WorkspaceSection(id: 'hidden-titles', label: 'Hidden Titles', icon: const Icon(Icons.video_library_outlined), description: 'Manage hidden titles in your library.', builder: (_) => const EntertainmentStudio(initialTab: 'Hidden', showTabs: false)),

    WorkspaceSection(
      id: 'sources',
      label: 'IPTV Accounts',
      icon: const Icon(Icons.storage),
      description: 'Manage your media sources and provider connections.',
      builder: (_) => const SettingsScreen(section: 'Sources', embedded: true),
    ),
    WorkspaceSection(
      id: 'general',
      label: 'General Preferences',
      icon: const Icon(Icons.settings),
      description: 'Application behavior, playback and general preferences.',
      builder: (_) =>
          const SettingsScreen(section: 'General & Playback', embedded: true),
    ),
    WorkspaceSection(
      id: 'storage',
      label: 'Downloads & Storage',
      icon: const Icon(Icons.folder_open),
      description: 'Manage downloads and storage locations.',
      builder: (_) =>
          const SettingsScreen(section: 'Downloads & Storage', embedded: true),
    ),
    WorkspaceSection(
      id: 'library',
      label: 'Library Visibility',
      icon: const Icon(Icons.settings_backup_restore_outlined),
      description: 'Manage library visibility, backups and stored data.',
      builder: (_) =>
          const SettingsScreen(section: 'Library & Backups', embedded: true),
    ),
    WorkspaceSection(
      id: 'account',
      label: 'Cloud Account',
      icon: const Icon(Icons.account_circle_outlined),
      description: 'Account and synchronization options for this edition.',
      builder: (_) => const CloudSyncScreen(),
    ),
    WorkspaceSection(
      id: 'help',
      label: 'Help & Tutorial',
      icon: const Icon(Icons.info_outline),
      description:
          'Demo Mode, help, privacy, application information and updates.',
      builder: (_) => const SettingsScreen(
        section: 'Help, Privacy & Updates',
        embedded: true,
      ),
    ),
    WorkspaceSection(
      id: 'live',
      label: 'Live TV',
      icon: const Icon(Icons.live_tv),
      description: 'Channel preview and Live TV behavior.',
      builder: (_) => const SettingsScreen(section: 'Live TV', embedded: true),
    ),
    WorkspaceSection(
      id: 'storage-locations',
      label: 'Storage Locations',
      icon: const Icon(Icons.folder_open),
      description: 'Download and recording destinations.',
      builder: (_) => const DownloadStorageScreen(embedded: true),
    ),
    WorkspaceSection(
      id: 'backgrounds',
      label: 'Backgrounds',
      icon: const Icon(Icons.wallpaper_outlined),
      description: 'Local gallery, image imports, adjustments and device/section overrides.',
      builder: (_) => const BackgroundEditor(),
    ),
    WorkspaceSection(
      id: 'about-updates',
      label: 'About & Updates',
      icon: const Icon(Icons.info_outline),
      description:
          'Version, release information, updates, privacy and licenses.',
      builder: (_) => const AboutScreen(embedded: true),
    ),
    WorkspaceSection(
      id: 'metadata',
      label: 'Metadata & Ratings',
      icon: const Icon(Icons.star_outline),
      description: 'Local providers, ratings, discovery preferences and metadata caching.',
      builder: (_) =>
          const EntertainmentStudio(initialTab: 'Metadata & Ratings'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (section == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.settingsTitle)),
        body: BstvCustomizeScreen(
          editSession: editSession,
          demoProgress: demo?.unlocks,
          initialCategory: initialCategory,
          settingsSections: demo == null
              ? _sections()
              : [
                  WorkspaceSection(
                    id: 'general',
                    label: 'Demo Settings',
                    icon: const Icon(Icons.settings),
                    description:
                        'Isolated sample settings and simulated services.',
                    builder: (_) => DemoSettingsPage(session: demo!),
                  ),
                  WorkspaceSection(
                    id: 'account',
                    label: 'Cloud Account',
                    icon: const Icon(Icons.account_circle_outlined),
                    description: 'Simulated cloud account; no real connection.',
                    builder: (_) => DemoCloudPage(session: demo!),
                  ),
                  WorkspaceSection(
                    id: 'backgrounds',
                    label: 'Backgrounds',
                    icon: const Icon(Icons.wallpaper_outlined),
                    description:
                        'Shared background editor with isolated Demo memory.',
                    builder: (_) => const BackgroundEditor(),
                  ),
                  WorkspaceSection(
                    id: 'about-updates',
                    label: 'About & Updates',
                    icon: const Icon(Icons.info_outline),
                    description: 'Shared application information with simulated update services.',
                    builder: (_) => const AboutScreen(embedded: true),
                  ),
                ],
        ),
      );
    }
    bool show(String value) => section == value;
    final body = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: embedded ? double.infinity : 840),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          scrollCacheExtent: tvCache(3000),
          children: [
            if (show('Sources')) _SourcesSection(),
            if (show('Help, Privacy & Updates'))
              ListTile(
                key: const Key('open-private-demo'),
                leading: const Icon(Icons.preview_outlined),
                title: const Text('Explore Demo Mode'),
                subtitle: const Text(
                  'Fictional isolated library. Your real accounts stay separate.',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DemoPreviewScreen(),
                  ),
                ),
              ),
            if (show('Live TV')) _LiveTvSection(),
            if (Platform.isWindows && show('General & Playback'))
              const Padding(
                padding: EdgeInsets.all(16),
                child: WindowsStartupWindowSettings(),
              ),
            if (show('General & Playback')) const _PreferencesSection(includeAppearance: false),
            if (show('Theme mode')) const _PreferencesSection(appearanceOnly: true),
            if (show('Updates') || (show('Help, Privacy & Updates') && !embedded)) _UpdatesSection(),
            if (show('Downloads & Storage')) const DownloadSettings(),
            if (show('Library & Backups')) _HiddenCategoriesSection(),
            if (show('Recovery') || (show('Library & Backups') && !embedded)) _BackupSection(),
            if ((show('Recovery') || (show('Library & Backups') && !embedded)) && demo == null)
              const RecoverySection(),
            if (show('Recovery') || (show('Library & Backups') && !embedded)) _ClearSection(),
            if (show('Help, Privacy & Updates')) TourHelpTile(),
            if (show('Help, Privacy & Updates')) _AboutTile(),
          ],
        ),
      ),
    );
    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: body,
    );
  }
}

class _LiveTvSection extends StatelessWidget {
  const _LiveTvSection();
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    return _Section(
      title: 'Live TV',
      children: [
        SwitchListTile(
          title: const Text('Automatically Preview Selected Channels'),
          subtitle: const Text(
            'Starts a muted preview when opening current-program details outside an active player. Browsing the in-player guide never switches streams.',
          ),
          value: model.prefs.autoPreviewSelectedChannels,
          onChanged: (value) => model.setLiveTvBehavior(autoPreview: value),
        ),
        ListTile(
          title: const Text('After Selecting Channel'),
          subtitle: Text(
            model.prefs.keepLiveGuideOpen
                ? 'Keep Guide Open with Video Preview'
                : 'Close Guide and Watch Fullscreen',
          ),
          onTap: () async {
            final value = await showDialog<bool>(
              context: context,
              builder: (dialog) => SimpleDialog(
                title: const Text('After Selecting Channel'),
                children: [
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('Close Guide and Watch Fullscreen'),
                  ),
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('Keep Guide Open with Video Preview'),
                  ),
                ],
              ),
            );
            if (value != null) model.setLiveTvBehavior(keepGuideOpen: value);
          },
        ),
      ],
    );
  }
}

/// A titled group of rows on a card, with an optional note under it.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.note});
  final String? title;
  final List<Widget> children;
  final Widget? note;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Semantics(
                header: true,
                child: Text(
                  title!,
                  style: t.titleSmall?.copyWith(color: cs.primary),
                ),
              ),
            ),
          LayeredPanel(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: DefaultTextStyle.merge(
                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                child: note!,
              ),
            ),
        ],
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final l = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          autofocus: isTelevision,
          onPressed: () => Navigator.pop(c, false),
          child: Text(l.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(
            action,
            style: TextStyle(color: Theme.of(c).colorScheme.error),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}

class _SourcesSection extends StatefulWidget {
  const _SourcesSection();

  @override
  State<_SourcesSection> createState() => _SourcesSectionState();
}

class _SourcesSectionState extends State<_SourcesSection> {
  @override
  void initState() {
    super.initState();
    final m = context.read<LibraryModel>();
    for (final a in m.accounts) {
      m.refreshSubscription(a); // the expiry date of each Xtream subscription, when the panel gives one
    }
  }

  /// One source. On a TV the buttons sit beside the tile, not inside it: the remote moves between neighbours, never into a child.
  Widget _sourceRow(
    BuildContext context,
    LibraryModel m,
    AppLocalizations l,
    ColorScheme cs,
    int i,
    Account a,
  ) {
    final refresh = IconButton(
      icon: const Icon(Icons.refresh),
      tooltip: l.syncNow,
      onPressed: m.syncing ? null : () => m.sync([a]),
    );
    final delete = IconButton(
      icon: const Icon(Icons.delete_outline),
      tooltip: l.settingsDelete,
      onPressed: () async {
        if (await confirm(
          context,
          title: a.name,
          message: l.sourceDeleteWarn,
          action: l.settingsDelete,
        )) {
          await m.deleteAccount(a);
        }
      },
    );
    final tile = ListTile(
      key: Key('source-${a.id}'),
      autofocus: isTelevision && i == 0,
      leading: Icon(
        a.kind == AccountKind.xtream ? Icons.dns_outlined : Icons.list_alt,
        color: cs.primary,
      ),
      title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              a.kind == AccountKind.xtream ? l.kindXtream : l.kindM3u,
              if (a.kind == AccountKind.xtream) a.username,
            ].whereType<String>().join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (m.subscriptions[a.id] case final s? when s.expires != null)
            SubscriptionLine(s),
        ],
      ),
      trailing: isTelevision
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [refresh, delete]),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SourceFormScreen(edit: a)),
      ),
    );
    if (!isTelevision) return tile;
    final row = Row(
      children: [
        Expanded(child: tile),
        refresh,
        delete,
        const SizedBox(width: 8),
      ],
    );
    return i == 0 ? TvEntry(child: row) : row;
  }

  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return _Section(
      title: l.settingsAccounts,
      note: m.syncing
          ? Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    value: m.syncProgress,
                    strokeWidth: 2,
                  ),
                ),
                const SizedBox(width: 8),
                Text(syncStatusText(context, m.syncProgress)),
              ],
            )
          : m.syncMessage != null
          ? Text(
              '${l.syncFailed}: ${m.syncMessage}',
              style: TextStyle(color: cs.error),
            )
          : null,
      children: [
        const _StartupPlaylistTile(),
        for (final (i, a) in m.accounts.indexed)
          _sourceRow(context, m, l, cs, i, a),
        ListTile(
          key: const Key('add-source-tile'),
          leading: Icon(Icons.add_circle, color: cs.primary),
          title: Text(l.accountAdd),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SourceFormScreen()),
          ),
        ),
      ],
    );
  }
}

/// Startup policy is separate from switching the currently visible library.
class _StartupPlaylistTile extends StatelessWidget {
  const _StartupPlaylistTile();

  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    final options = <String, String>{
      'last': 'Last used playlist',
      if (m.accounts.length > 1) 'all': 'All playlists',
      for (final a in m.accounts)
        if (a.id != null) a.id.toString(): a.name,
    };
    final saved = m.prefs.startupPlaylist ?? 'last';
    final selected = options.containsKey(saved) ? saved : 'last';
    return ListTile(
      key: const Key('startup-playlist'),
      leading: const Icon(Icons.playlist_play),
      title: const Text('Startup playlist'),
      subtitle: Text(options[selected]!),
      onTap: () async {
        final choice = await showDialog<String>(
          context: context,
          builder: (d) => SimpleDialog(
            title: const Text('Open at startup'),
            children: [
              for (final entry in options.entries)
                ListTile(
                  autofocus: isTelevision && entry.key == selected,
                  title: Text(entry.value),
                  trailing: entry.key == selected
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(d, entry.key),
                ),
              if (isTelevision)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(d),
                  child: const Text('Cancel'),
                ),
            ],
          ),
        );
        if (choice == null || !context.mounted) return;
        try {
          await m.setStartupPlaylist(choice == 'last' ? null : choice);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showPageNotice(
              const SnackBar(content: Text('Could not save startup playlist')),
            );
          }
        }
      },
    );
  }
}

class _PreferencesSection extends StatelessWidget {
  const _PreferencesSection({this.includeAppearance = true, this.appearanceOnly = false});
  final bool includeAppearance, appearanceOnly;

  @override
  Widget build(BuildContext context) {
    final m = context.watch<LibraryModel>();
    final l = AppLocalizations.of(context);
    final labels = {
      0: l.settingsRefresh0,
      6: l.settingsRefresh6,
      12: l.settingsRefresh12,
      24: l.settingsRefresh24,
    };
    return Column(
      children: [
        _Section(
          title: null,
          children: [
            if (!appearanceOnly) ListTile(
              title: Text(l.settingsRefresh),
              subtitle: Text(labels[m.refreshHours] ?? labels[0]!),
              onTap: () async {
                final h = await showDialog<int>(
                  context: context,
                  builder: (c) => SimpleDialog(
                    title: Text(l.settingsRefresh),
                    children: [
                      for (final e in labels.entries)
                        ListTile(
                          autofocus:
                              isTelevision &&
                              e.key ==
                                  (labels.containsKey(m.refreshHours)
                                      ? m.refreshHours
                                      : 0),
                          title: Text(e.value),
                          trailing: e.key == m.refreshHours
                              ? Icon(
                                  Icons.check,
                                  color: Theme.of(c).colorScheme.primary,
                                )
                              : null,
                          onTap: () => Navigator.pop(c, e.key),
                        ),
                    ],
                  ),
                );
                if (h != null) m.setRefreshHours(h);
              },
            ),
            if (includeAppearance) ListTile(
              title: Text(l.settingsAppearance),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: 'system',
                      label: Text(
                        l.settingsSystem,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment(
                      value: 'light',
                      label: Text(
                        l.appearanceLight,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment(
                      value: 'dark',
                      label: Text(
                        l.appearanceDark,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  selected: {m.prefs.appearance},
                  onSelectionChanged: (s) => m.setAppearance(s.first),
                ),
              ),
            ),
            if (!appearanceOnly) SwitchListTile(
              key: const Key('favorites-az-switch'),
              title: Text(l.settingsFavoritesAZ),
              value: m.prefs.favoritesSortAZ,
              onChanged: m.setFavoritesSortAZ,
            ),
          ],
        ),
        if (!appearanceOnly) _Section(
          title: null,
          note: Text(Missing.languageNote),
          children: [
            ListTile(
              title: Text(l.settingsInterfaceLanguage),
              trailing: Text(languageName(Localizations.localeOf(context))),
            ),
          ],
        ),
      ],
    );
  }
}

/// Whether to ask github.com now and then if a newer APK is out, a button to ask right now, and the answer.
class _UpdatesSection extends StatelessWidget {
  const _UpdatesSection();
  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.system_update),
    title: const Text('About & Updates'),
    subtitle: const Text(
      'Automatic checks, release notes, verified downloads and installation',
    ),
    onTap: () => openUpdates(context),
  );
}

class _HiddenCategoriesSection extends StatefulWidget {
  const _HiddenCategoriesSection();
  @override
  State<_HiddenCategoriesSection> createState() =>
      _HiddenCategoriesSectionState();
}

class _HiddenCategoriesSectionState extends State<_HiddenCategoriesSection> {
  late final _c = TextEditingController(
    text: context.read<LibraryModel>().prefs.hiddenWords,
  );
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = context.read<LibraryModel>();
    return _Section(
      title: l.settingsHideCategories,
      note: Text(l.settingsHideCategoriesNote),
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TvEditable(
            builder: (_, node, readOnly, done) => TextField(
              key: const Key('hidden-words'),
              controller: _c,
              focusNode: node,
              readOnly: readOnly,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l.settingsHideCategoriesWords,
                hintText: 'xxx, adult',
              ),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 600),
                  () => m.setHiddenWords(v),
                ); // applied once typing pauses
              },
              onSubmitted: (_) => done(),
            ),
          ),
        ),
      ],
    );
  }
}

class _BackupSection extends StatelessWidget {
  const _BackupSection();

  void _say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
          .showPageNotice(SnackBar(content: Text(text)));

  Future<void> _import(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final m = context.read<LibraryModel>();
    try {
      final f = await FilePicker.pickFile(type: FileType.any);
      if (f == null) return;
      if ((await f.length() ?? 0) > Backup.maxBytes) throw BackupError.tooLarge;
      await m.importBackup(await f.readAsBytes());
      if (context.mounted) _say(context, l.backupImported);
    } on BackupError catch (e) {
      if (context.mounted) {
        _say(context, switch (e) {
          BackupError.tooLarge => l.backupErrorTooLarge,
          BackupError.unsupportedVersion => l.backupErrorVersion,
          BackupError.invalid => l.backupErrorInvalid,
        });
      }
    } catch (e) {
      if (context.mounted) _say(context, '${l.backupFailed}: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isTelevision) return const SizedBox.shrink(); // the file picker needs a file manager, which a TV does not have
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return _Section(
      title: l.settingsBackup,
      note: Text(l.backupWarn),
      children: [
        ListTile(
          leading: Icon(Icons.download, color: cs.primary),
          title: Text(l.backupImport),
          onTap: () => _import(context),
        ),
      ],
    );
  }
}

class _ClearSection extends StatelessWidget {
  const _ClearSection();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = context.read<LibraryModel>();
    final cs = Theme.of(context).colorScheme;
    final kinds = {
      ClearKind.history: (l.clearHistory, l.clearHistoryWarn),
      ClearKind.favorites: (l.clearFavorites, l.clearFavoritesWarn),
      ClearKind.images: (l.clearImages, l.clearImagesWarn),
    };
    return _Section(
      title: l.settingsClearData,
      children: [
        for (final e in kinds.entries)
          ListTile(
            key: Key('clear-${e.key.name}'),
            title: Text(e.value.$1, style: TextStyle(color: cs.error)),
            onTap: () async {
              if (await confirm(
                context,
                title: e.value.$1,
                message: e.value.$2,
                action: l.clearConfirm,
              )) {
                await m.clear(e.key);
              }
            },
          ),
      ],
    );
  }
}

class _AboutTile extends StatelessWidget {
  const _AboutTile();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _Section(
      title: null,
      children: [
        ListTile(
          key: const Key('about-tile'),
          leading: Icon(
            Icons.info_outline,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: Text(l.settingsAbout),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AboutScreen())),
        ),
      ],
    );
  }
}

/// The language's own name (the 31 languages of the app).
String languageName(Locale l) {
  const names = {
    'ar': 'العربية',
    'bg': 'Български',
    'bn': 'বাংলা',
    'cs': 'Čeština',
    'de': 'Deutsch',
    'el': 'Ελληνικά',
    'en': 'English',
    'es': 'Español',
    'fa': 'فارسی',
    'fr': 'Français',
    'he': 'עברית',
    'hi': 'हिन्दी',
    'hu': 'Magyar',
    'id': 'Indonesia',
    'it': 'Italiano',
    'ja': '日本語',
    'ko': '한국어',
    'nl': 'Nederlands',
    'pl': 'Polski',
    'pt': 'Português',
    'ro': 'Română',
    'ru': 'Русский',
    'sq': 'Shqip',
    'sv': 'Svenska',
    'th': 'ไทย',
    'tr': 'Türkçe',
    'uk': 'Українська',
    'ur': 'اردو',
    'vi': 'Tiếng Việt',
  };
  if (l.languageCode == 'zh') return l.scriptCode == 'Hant' ? '繁體中文' : '简体中文';
  return names[l.languageCode] ?? l.toLanguageTag();
}

/// "Expires 12 Mar 2027 · Days left: 140": orange within a week, red once it ended. Nothing when the panel gave no date.
class SubscriptionLine extends StatelessWidget {
  const SubscriptionLine(this.info, {super.key, this.now});
  final SubscriptionInfo info;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final end = info.expires;
    if (end == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final at = now ?? DateTime.now();
    final state = info.state(at);
    String date;
    try {
      date = DateFormat.yMMMd(Localizations.localeOf(context).toString())
          .format(end);
    } catch (_) {
      date = end.toIso8601String().substring(
        0,
        10,
      ); // a locale intl has no date data for
    }
    final text = state == SubscriptionState.expired
        ? l.subExpired(date)
        : '${l.subExpires(date)} · ${l.subDaysLeft(info.daysLeft(at) ?? 0)}';
    final color = switch (state) {
      SubscriptionState.expired => cs.error,
      SubscriptionState.soon => Colors.orange,
      _ => cs.onSurfaceVariant,
    };
    return Text(
      text,
      key: const Key('subscription-line'),
      style: TextStyle(color: color, fontSize: 12),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
