import 'package:iptvmac/ui/page_notice.dart';
import 'package:iptvmac/ui/demo_session.dart';
import 'package:iptvmac/ui/demo_pages.dart';
import 'package:flutter/material.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/app/player_host.dart';
import 'package:iptvmac/app/watch_progress.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/core/library_organizer.dart';
import 'package:iptvmac/player/play_request.dart';
import 'package:iptvmac/player/player_screen.dart';
import 'package:iptvmac/ui/details_sheet.dart';
import 'package:iptvmac/ui/series_screen.dart';
import 'package:iptvmac/ui/tv.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/bstv/core_services.dart';
import 'package:iptvmac/bstv/live_guide_workspace.dart';

/// Builds the player screen. Tests replace it to see what the shell hands to the player.
@visibleForTesting
Widget Function(PlayRequest, PlayerHost) playerBuilder = (r, h) =>
    PlayerScreen(request: r, host: h, guideBuilder: buildLiveGuideWorkspace);

/// A tap on an item: a series opens its episodes, a movie its details sheet, a channel (or a direct link) plays.
Future<void> openItem(
  BuildContext context,
  Item item, {
  List<Item> zapList = const [],
  bool chooseVersion = true,
}) async {
  final demo = context.read<DemoSession?>();
  if (demo != null) return showDemoDetails(context, demo, item);
  final model = context.read<LibraryModel>();
  final store = EntertainmentStore(model.db.raw);
  if (chooseVersion && item.type != ItemType.live &&
      store.settings['groupVersions'] == true) {
    final key = store.cachedVersionKey(item);
    if (key != null) {
      final alternatives = model.allOrganizedLibrary.titles.where((title) =>
        (model.allPlaylists || title.item.accountId == item.accountId) &&
        EntertainmentStore.versionKey(title.item, title.info) == key &&
        !store.hidden(title.item)).toList();
      if (alternatives.length > 1) {
        final selected = await showDialog<Item>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Choose a content version'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final title in alternatives)
                  ListTile(
                    autofocus: libraryKey(title.item) == libraryKey(item),
                    title: Text(title.item.name),
                    subtitle: Text('${model.accountById(title.item.accountId)?.name ?? 'Playlist'} · ${title.item.containerExt ?? 'Format unknown'}'),
                    onTap: () => Navigator.pop(dialog, title.item),
                  ),
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel'))],
          ),
        );
        if (selected == null || !context.mounted) return;
        return openItem(context, selected, zapList: zapList, chooseVersion: false);
      }
    }
  }
  if (model.opensSeries(item)) {
    tvExpectEntry(); // the series page loads its episodes; its Play button takes focus when they are there
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => SeriesScreen(series: item)),
    );
    return;
  }
  // On a TV the sheet is also where a direct-link movie gets its favorite star (a phone uses a long press for that).
  if (item.type == ItemType.movie && (item.directURL == null || isTelevision)) {
    return showItemDetails(context, item);
  }
  return playItem(context, item, zapList: zapList);
}

/// Continue watching: a series resumes the episode that was left, at its minute (its next episodes follow); a movie resumes at its minute.
/// Without the episode list in the cache the series screen opens instead.
Future<void> resumeEntry(BuildContext context, ContinueEntry entry) async {
  final demo = context.read<DemoSession?>();
  if (demo != null) return showDemoDetails(context, demo, entry.item);
  final model = context.read<LibraryModel>();
  final r = model.resumeRequest(entry);
  if (r != null) return openPlayer(context, r);
  if (model.passwordPrompt != null || model.syncMessage != null) {
    return; // the root asks for the password / shows what went wrong
  }
  return openItem(context, entry.item, chooseVersion: false);
}

/// Plays a movie or channel. With no stored password the model asks for it instead (the root shows the dialog).
Future<void> playItem(
  BuildContext context,
  Item item, {
  List<Item> zapList = const [],
  bool preview = false,
}) async {
  final demo = context.read<DemoSession?>();
  if (demo != null) return showDemoDetails(context, demo, item);
  final r = context.read<LibraryModel>().requestFor(item);
  if (r != null) {
    await openPlayer(
      context,
      preview
          ? PlayRequest(
              title: r.title,
              url: r.url,
              isLive: r.isLive,
              item: r.item,
              subtitle: r.subtitle,
              preview: true,
            )
          : r,
      zapList: zapList,
    );
  }
}

/// Pushes the player. The host is the app's side of the contract in lib/player/play_request.dart.
Future<void> openPlayer(
  BuildContext context,
  PlayRequest r, {
  List<Item> zapList = const [],
}) async {
  if (context.read<DemoSession?>() != null) {
    ScaffoldMessenger.of(context).showPageNotice(const SnackBar(content: Text('Playback is disabled in Demo Mode.')));
    return;
  }
  final model = context.read<LibraryModel>();
  final nav = Navigator.of(context);
  final dvr = context.read<CoreServices?>()?.dvr;
  var accountId = r.item?.accountId;
  if (accountId != null && dvr != null && !dvr.acquirePlayback(accountId)) {
    ScaffoldMessenger.of(context).showPageNotice(
      const SnackBar(
        content: Text(
          'Provider connection limit reached. Stop an active recording or download first.',
        ),
      ),
      important: true,
    );
    return;
  }
  var closed = false;
  final host = ShellPlayerHost(
    model,
    zapList: zapList,
    onClose: () {
      if (closed) return; // a second close must not pop the screen below
      closed = true;
      nav.pop(); // a real pop: the player screen blocks a plain back (PopScope) and asks us to leave
    },
    onShowDetails: (item) => showItemDetails(nav.context, item, playing: true),
    beforeReplacement: (next) {
      final nextId = next.item?.accountId;
      if (nextId == accountId || dvr == null) return true;
      if (nextId != null && !dvr.acquirePlayback(nextId)) {
        ScaffoldMessenger.of(context).showPageNotice(
          const SnackBar(
            content: Text(
              'Provider connection limit reached. The current channel remains selected.',
            ),
          ),
      important: true,
        );
        return false;
      }
      if (accountId != null) dvr.releasePlayback(accountId!);
      accountId = nextId;
      return true;
    },
  );
  model.updater.setPlaybackActive(true);
  try {
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => playerBuilder(r, host),
        fullscreenDialog: true,
        settings: const RouteSettings(name: playerRouteName),
      ),
    );
  } finally {
    model.updater.setPlaybackActive(false);
    if (accountId != null) dvr?.releasePlayback(accountId!);
  }
  closed = true;
  model.reloadContinue();
}
