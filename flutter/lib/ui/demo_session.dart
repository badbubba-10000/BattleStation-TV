import 'package:iptvmac/core/library_organizer.dart';

// Offline demonstration session. All catalog, settings and secrets are isolated.
import 'dart:io';

import 'package:flutter/foundation.dart' hide Category;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/app/update_manager.dart';
import 'package:iptvmac/bstv/core_services.dart';
import 'package:iptvmac/bstv/feature_store.dart';
import 'package:iptvmac/bstv/feature_models.dart';
import 'package:iptvmac/bstv/guide_service.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/unlockables.dart';
import 'package:iptvmac/core/app_database.dart';
import 'package:iptvmac/core/item_info.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/release_update.dart';
import 'package:iptvmac/core/secret_store.dart';
import 'package:iptvmac/core/user_data.dart';
import 'package:iptvmac/downloads/download_entry.dart';
import 'package:iptvmac/downloads/downloads_model.dart';

import 'demo_downloads.dart';

// Do not use SharedPreferences.setMockInitialValues here: that replaces the
// process-wide store and can affect the user's active session.
class DemoPreferences implements SharedPreferences {
  final _values = <String, Object>{};
  @override
  Set<String> getKeys() => _values.keys.toSet();
  @override
  Object? get(String key) => _values[key];
  @override
  bool containsKey(String key) => _values.containsKey(key);
  @override
  bool? getBool(String key) => _values[key] as bool?;
  @override
  int? getInt(String key) => _values[key] as int?;
  @override
  double? getDouble(String key) => _values[key] as double?;
  @override
  String? getString(String key) => _values[key] as String?;
  @override
  List<String>? getStringList(String key) {
    final value = _values[key] as List<String>?;
    return value == null ? null : List<String>.of(value);
  }

  Future<bool> _set(String key, Object value) async {
    _values[key] = value;
    return true;
  }

  @override
  Future<bool> setBool(String key, bool value) => _set(key, value);
  @override
  Future<bool> setInt(String key, int value) => _set(key, value);
  @override
  Future<bool> setDouble(String key, double value) => _set(key, value);
  @override
  Future<bool> setString(String key, String value) => _set(key, value);
  @override
  Future<bool> setStringList(String key, List<String> value) =>
      _set(key, List<String>.of(value));
  @override
  Future<bool> remove(String key) async {
    _values.remove(key);
    return true;
  }

  @override
  Future<bool> clear() async {
    _values.clear();
    return true;
  }

  @override
  Future<void> reload() async {}
  @override
  Future<bool> commit() async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Unsupported demo preference operation: ${invocation.memberName}',
  );
}

class DemoOfflineClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    throw StateError('Network access is disabled in Demo Mode.');
  }
}

class _DemoUpdateHost extends UpdateInstallHost {
  @override
  Future<Directory> folder() async =>
      throw StateError('No real update files in Demo Mode.');
  @override
  Future<void> validate(File file, AppRelease release) async =>
      throw StateError('No real updates in Demo Mode.');
  @override
  Future<void> install(
    File file,
    AppRelease release, {
    required bool restart,
  }) async => throw StateError('No installation in Demo Mode.');
}

// The actual dashboard renderer reads the same download-entry model shape.
// The adapter exposes simulated progress only, with no engine or files.
class _DemoDownloadView extends DownloadsModel {
  _DemoDownloadView(this.transfers) : super.disabled() {
    transfers.addListener(notifyListeners);
  }
  final DemoDownloads transfers;
  @override
  List<DownloadEntry> get entries => [
    for (final transfer in transfers.entries)
      DownloadEntry(
        id: transfer.title,
        accountId: 1,
        type: transfer.type,
        streamId: transfer.title,
        title: transfer.title,
        ext: 'mp4',
        path: '',
        status: switch (transfer.state) {
          DemoTransferState.running => DownloadStatus.running,
          DemoTransferState.paused => DownloadStatus.paused,
          DemoTransferState.cancelled => DownloadStatus.canceled,
          DemoTransferState.done => DownloadStatus.done,
        },
        bytes: (transfer.progress * 1000000000).round(),
        total: 1000000000,
      ),
  ];
  @override
  void dispose() {
    transfers.removeListener(notifyListeners);
    super.dispose();
  }
}

class DemoSession extends ChangeNotifier {
  DemoSession({this.appVersion});

  // Read-only metadata inherited from the real app, never its account data.
  final String? appVersion;
  static const liveEnabled = true;
  final preferences = DemoPreferences();
  final db = AppDatabase.memory();
  final featureStore = FeatureStore(':memory:');
  final client = DemoOfflineClient();
  final transfers = DemoDownloads();
  final unlocks = UnlockProgress.demo();
  final backups = <String, BstvThemePackage>{};
  bool cloudSignedIn = false;
  String get updateResult => model.updater.status;
  final titles = <Item>[];
  final episodes = <String, List<Episode>>{};
  final guide = <(Item, GuideProgramme)>[];
  late final downloads = _DemoDownloadView(transfers);
  late final model = LibraryModel(
    db: db,
    secrets: MemorySecretStore(),
    prefs: preferences,
    dbPath: ':memory:',
    syncRunner: (_, _, progress) async {
      progress(1);
      return null;
    },
    client: client,
    updateClient: ReleaseClient(client: DemoOfflineClient()),
    updateHost: _DemoUpdateHost(),
    appVersion: appVersion,
    simulateUpdates: true,
    autoRefresh: false,
  );
  late final core = CoreServices(
    featureStore,
    model,
    '',
    MemoryGuideSecrets(),
    guideClient: DemoOfflineClient(),
  );
  bool _closed = false;

  Future<void> initialize() async {
    final account = db.write((d) {
      final a = Account(
        name: 'Fictional demo library',
        kind: AccountKind.m3u,
      ).insert(d);
      const movies = [
        (
          'Midnight Circuit',
          'Action',
          'A courier follows a mysterious signal through a futuristic city.',
        ),
        (
          'The Last Signal',
          'Sci-Fi',
          'Two engineers discover an unexpected message from a distant station.',
        ),
        (
          'Harbor Lights',
          'Drama',
          'A family returns to a small coastal town to start again.',
        ),
        (
          'The Hidden Trail',
          'Mystery',
          'A trail map leads an amateur explorer to a forgotten village.',
        ),
        (
          'Neon Horizon',
          'Adventure',
          'A team of inventors explores an abandoned transport network.',
        ),
        (
          'Sunday Detour',
          'Comedy',
          'An accidental road trip turns a routine weekend into an adventure.',
        ),
        (
          'Paper Moons',
          'Drama',
          'An illustrator and a musician rebuild their creative lives.',
        ),
        (
          'The Glass Garden',
          'Mystery',
          'A caretaker discovers an impossible pattern in a greenhouse.',
        ),
        (
          'Winter Relay',
          'Action',
          'A rescue team races a fictional storm to deliver supplies.',
        ),
        (
          'Beyond Blue',
          'Documentary',
          'A fictional exploration of distant oceans and wildlife.',
        ),
        (
          'Copper Sky',
          'Sci-Fi',
          'A pilot discovers a hidden city above the clouds.',
        ),
        (
          'The Quiet Harbor',
          'Comedy',
          'A seaside festival brings unlikely neighbors together.',
        ),
      ];
      const series = [
        (
          'Northbound',
          'Adventure',
          'A small team journeys across an imaginary northern wilderness.',
        ),
        (
          'The Archive',
          'Mystery',
          'Archivists piece together the history of a vanished fictional town.',
        ),
        (
          'City After Dark',
          'Crime',
          'A detective follows clues through a sprawling fictional city.',
        ),
        (
          'Wild Frontier',
          'Documentary',
          'A sample nature series with imagined ecosystems.',
        ),
        (
          'Second Sunrise',
          'Drama',
          'Three friends begin new lives in a mountain community.',
        ),
        (
          'Orbit Seven',
          'Sci-Fi',
          'A station crew solves extraordinary everyday problems.',
        ),
        (
          'Kitchen Stories',
          'Comedy',
          'Neighbors compete in a fictional cooking club.',
        ),
        (
          'The Long Weekend',
          'Mystery',
          'A group of travelers finds a puzzle at a remote lodge.',
        ),
      ];
      for (final (type, data) in [
        (ItemType.movie, movies),
        (ItemType.series, series),
      ]) {
        for (final genre in data.map((row) => row.$2).toSet()) {
          Category(
            accountId: a.id!,
            type: type,
            remoteId: genre,
            name: genre,
          ).insert(d);
        }
        for (final (index, row) in data.indexed) {
          final id = 'demo-${type.name}-$index';
          final item = Item(
            accountId: a.id!,
            type: type,
            name: row.$1,
            streamId: id,
            categoryId: row.$2,
            rating: '8.0',
            containerExt: 'mp4',
          ).insert(d);
          titles.add(item);
          final info = ItemInfo()
            ..collectionId = (type == ItemType.movie && index < 2
                ? 'fictional-circuit'
                : null)
            ..collectionName = (type == ItemType.movie && index < 2
                ? 'Fictional Circuit Collection'
                : null)
            ..title = row.$1
            ..plot = row.$3
            ..genre = row.$2
            ..year = 2026
            ..rating = 8
            ..durationMinutes = type == ItemType.movie ? 105 : 44;
          ItemInfoStore.save(
            d,
            accountId: a.id!,
            type: type,
            streamId: id,
            info: info,
          );
          if (type == ItemType.series) {
            episodes[id] = [
              for (var season = 1; season <= 2; season++)
                for (var number = 1; number <= 6; number++)
                  Episode(
                    accountId: a.id!,
                    seriesId: id,
                    season: season,
                    number: number,
                    title: 'Chapter $number',
                    streamId: '$id-$season-$number',
                    containerExt: 'mp4',
                  ).insert(d),
            ];
          }
        }
      }
      {
        Category(
          accountId: a.id!,
          type: ItemType.live,
          remoteId: 'Sample channels',
          name: 'Sample channels',
        ).insert(d);
        for (final (index, name) in [
          'Demo News 24',
          'Demo Cinema',
          'Demo Sports',
          'Demo Nature',
          'Demo Classics',
        ].indexed) {
          titles.add(
            Item(
              accountId: a.id!,
              type: ItemType.live,
              name: name,
              streamId: 'demo-live-$index',
              categoryId: 'Sample channels',
            ).insert(d),
          );
        }
      }
      final sampleMovie = titles.first;
      final sampleSeries = titles.firstWhere((t) => t.type == ItemType.series);
      LibraryOrganizer.toggleWatchlist(d, sampleSeries);
      LibraryOrganizer.toggleWatchlist(
        d,
        titles.where((t) => t.type == ItemType.movie).skip(2).first,
      );
      final collection = LibraryOrganizer.createCollection(
        d,
        a.id!,
        'Fictional Weekend Collection',
        description: 'Sample local collection. No playable media.',
      );
      LibraryOrganizer.addToCollection(d, collection, sampleMovie);
      LibraryOrganizer.addToCollection(d, collection, sampleSeries);
      LibraryOrganizer.markWatched(
        d,
        titles.where((t) => t.type == ItemType.movie).skip(1).first,
      );
      UserData.toggleFavorite(
        d,
        accountId: a.id!,
        type: sampleMovie.type,
        streamId: sampleMovie.streamId,
      );
      UserData.saveProgress(
        d,
        accountId: a.id!,
        type: sampleMovie.type,
        streamId: sampleMovie.streamId,
        position: 1800,
        duration: 6300,
      );
      return a;
    });
    {
      final now = DateTime.now();
      featureStore.saveSource(
        const GuideSource(
          id: 'demo-guide',
          name: 'Fictional guide',
          kind: GuideSourceKind.xmltv,
          enabled: false,
        ),
      );
      for (final item in titles.where((i) => i.type == ItemType.live)) {
        final channel = GuideChannel(
          sourceId: 'demo-guide',
          id: item.streamId,
          name: item.name,
        );
        featureStore.putChannel(channel);
        featureStore.mapChannel(channelKey(item), channel);
        final programmes = [
          for (var i = 0; i < 6; i++)
            GuideProgramme(
              sourceId: 'demo-guide',
              channelId: channel.id,
              title: [
                'Morning Report',
                'Feature Presentation',
                'Studio Highlights',
                'Discovery Hour',
                'Evening Showcase',
                'Late Edition',
              ][i],
              start: now.add(Duration(minutes: (i - 1) * 30)),
              end: now.add(Duration(minutes: i * 30)),
              description:
                  'Fictional schedule entry. No broadcast is available.',
            ),
        ];
        featureStore.replacePrograms(
          'demo-guide',
          programmes,
          channel: channel.id,
        );
        guide.addAll(programmes.map((p) => (item, p)));
      }
    }
    core.dvr.schedulingEnabled = false;
    await preferences.setString('playlist', '${account.id}');
    if (_closed) return;
    await model.loadAccounts();
    if (!_closed) model.setTab(ItemType.movie);
  }

  void simulateProgress(Item item, [Episode? episode]) {
    if (item.type == ItemType.live) return;
    db.write(
      (d) => UserData.saveProgress(
        d,
        accountId: item.accountId,
        type: item.type,
        streamId: episode == null ? item.streamId : 'ep:${episode.streamId}',
        position: 900,
        duration: 2700,
      ),
    );
    model.reloadContinue();
    notifyListeners();
  }

  void schedule(Item channel, GuideProgramme programme) {
    final now = DateTime.now();
    final start = programme.start.isAfter(now) ? programme.start : now;
    final job = RecordingJob(
      id: featureId(),
      accountId: channel.accountId,
      channelKey: channelKey(channel),
      channelName: channel.name,
      title: programme.title,
      start: start,
      end: start.add(const Duration(minutes: 30)),
      directory: 'Demo storage — no file',
      state: RecordingState.scheduled,
    );
    featureStore.saveJob(job);
    notifyListeners();
  }

  void setRecordingState(RecordingJob job, RecordingState state) {
    job.state = state;
    if (state == RecordingState.completed) job.bytes = 100000000;
    featureStore.saveJob(job);
    notifyListeners();
  }

  void signIn(bool value) {
    cloudSignedIn = value;
    notifyListeners();
  }

  void backup() {
    if (!cloudSignedIn || backups.length >= 5) return;
    final slot = List.generate(
      5,
      (i) => 'Demo backup ${i + 1}',
    ).firstWhere((name) => !backups.containsKey(name));
    backups[slot] = BstvThemePackage.decode(model.prefs.bstvTheme.encode());
    notifyListeners();
  }

  void deleteBackup(String name) {
    backups.remove(name);
    notifyListeners();
  }

  Future<void> checkUpdates() => model.updater.check(manual: true);

  @override
  void dispose() {
    _closed = true;
    downloads.dispose();
    transfers.dispose();
    unlocks.dispose();
    core.dispose();
    model.dispose();
    client.close();
    featureStore.close();
    db.close();
    super.dispose();
  }
}
