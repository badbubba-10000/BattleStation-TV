import 'package:iptvmac/core/entertainment_evolution.dart';

import 'update_manager.dart';
import 'update_appearance_reset.dart';

import 'package:sqlite3/sqlite3.dart' show Database;
import 'package:iptvmac/core/library_organizer.dart';

import 'update_install_host.dart';

import 'package:iptvmac/core/release_update.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:http/http.dart' as http;
import 'package:iptvmac/app/epg_cache.dart';
import 'package:iptvmac/app/prefs.dart';
import 'package:iptvmac/app/sync_worker.dart';
import 'package:iptvmac/app/watch_progress.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/core/android_update.dart';
import 'package:iptvmac/core/app_database.dart';
import 'package:iptvmac/core/backup.dart';
import 'package:iptvmac/core/category_filter.dart';
import 'package:iptvmac/core/errors.dart';
import 'package:iptvmac/core/item_info.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/refresh_schedule.dart';
import 'package:iptvmac/core/search.dart';
import 'package:iptvmac/core/series_prefs.dart';
import 'package:iptvmac/core/skip_marks.dart';
import 'package:iptvmac/core/secret_store.dart';
import 'package:iptvmac/core/subscription_info.dart';
import 'package:iptvmac/core/sync_service.dart';
import 'package:iptvmac/core/user_data.dart';
import 'package:iptvmac/core/xtream_client.dart';
import 'package:iptvmac/core/xtream_urls.dart';
import 'package:iptvmac/player/play_request.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/customization_profiles.dart';

enum SearchScope { category, type, everywhere }

enum ClearKind { history, favorites, images }

/// The app state (port of IPTVAppKit/LibraryModel.swift): playlists, the section being browsed, categories, search, favorites,
/// resume points, sync, EPG, preferences, backup. No widgets in here. Reads run on the UI isolate (30 ms for 5000 rows); the sync
/// runs through [SyncRunner] (a background isolate in the app).
class LibraryModel extends ChangeNotifier {
  Future<void> applyDeviceLayout(DeviceLayoutProfile? profile) async {
    await prefs.saveLayoutOverride(profile);
    notifyListeners();
  }

  Future<void> applyCustomizationProfiles(
    CustomizationProfiles profiles,
  ) async {
    await prefs.saveCustomizationProfiles(profiles);
    notifyListeners();
  }

  Future<void> applyBstvTheme(BstvThemePackage theme) async {
    await prefs.saveBstvTheme(theme);
    notifyListeners();
  }

  void setLiveTvBehavior({bool? autoPreview, bool? keepGuideOpen}) {
    if (autoPreview != null) prefs.autoPreviewSelectedChannels = autoPreview;
    if (keepGuideOpen != null) prefs.keepLiveGuideOpen = keepGuideOpen;
    notifyListeners();
  }

  LibraryModel({
    required this.db,
    required this.secrets,
    required SharedPreferences prefs,
    required String dbPath,
    SyncRunner? syncRunner,
    http.Client? client,
    this.updateClient,
    this.updateHost,
    this.simulateUpdates = false,
    this.dbMovedAside,
    this.searchDebounce = const Duration(milliseconds: 100),
    this.autoRefresh = true,
    this.appVersion,
    this.onClearImages,
    DateTime Function()? clock,
  }) : prefs = AppPrefs(prefs),
       _runner = syncRunner ?? isolateSyncRunner(dbPath),
       _client = client ?? http.Client(),
       _clock = clock ?? DateTime.now,
       _epg = EpgCache(clock: clock);

  final ReleaseClient? updateClient;
  final UpdateInstallHost? updateHost;
  final bool simulateUpdates;
  final AppDatabase db;
  final SecretStore secrets;
  final AppPrefs prefs;

  /// Set when the database file was corrupt and moved aside at launch (the shell tells the user).
  final String? dbMovedAside;
  final Duration searchDebounce;
  final bool autoRefresh;

  /// The installed version ("1.0.2"); null where there is no update check (tests, debug launchers).
  final String? appVersion;
  final Future<void> Function()? onClearImages;
  final SyncRunner _runner;
  final http.Client _client;
  final DateTime Function() _clock;
  final EpgCache _epg;

  // ---- state the screens read ----
  List<Account> accounts = [];
  Account? account;

  /// All playlists at once (results, search, favorites and categories span every account).
  bool allPlaylists = false;
  ItemType tab = ItemType.live;
  List<Category> categories = [];

  /// Items per category, by [categoryTag] (for the category screen).
  Map<String, int> categoryCounts = {};

  /// The section opens on the category screen; picking a category (or its All row) leads into the list, the filter button back.
  bool showCategoryIndex = true;

  /// "__all", "__fav", "__hist", or a category tag (see [categoryTag]).
  String selectedCategory = '__all';
  String searchText = '';
  SearchScope scope = SearchScope.category;
  List<Item> results = [];
  bool syncing = false;

  /// How far the running sync is, 0..1 (every playlist counted in All mode); null when none is running.
  double? syncProgress;
  String? syncMessage;

  /// Set when an Xtream account has no stored password: the shell asks for it.
  Account? passwordPrompt;
  Set<String> favoriteKeys = {};
  Map<ItemType, List<Item>> favoriteItems = {};
  List<ContinueEntry> continueMovies = [], continueSeries = [];

  /// The last item played (the list highlights it).
  int? lastPlayedId;
  DateTime? lastSync;

  /// What each Xtream panel said about its subscription (the expiry date), by playlist id: the last answers are kept in the preferences,
  /// the settings screen refreshes them (one login request per playlist).
  late Map<int, SubscriptionInfo> subscriptions = prefs.subscriptions;

  final _passwords = <int, String>{}; // loaded from [secrets] at start: the player host needs stream URLs synchronously
  final _episodeByUrl = <String, Episode>{};
  Timer? _searchTimer, _refreshTimer;
  var _syncGen = 0, _started = false, _disposed = false;

  Account? get playlist => allPlaylists ? null : account;
  int? get _scopeAccountId => allPlaylists ? null : account?.id;
  bool get _hasPlaylist => allPlaylists || account != null;
  CategoryFilter get categoryFilter => CategoryFilter(prefs.hiddenWords);
  int get refreshHours => prefs.refreshHours;
  List<ContinueEntry> continueEntries(ItemType t) => t == ItemType.movie
      ? continueMovies
      : t == ItemType.series
      ? continueSeries
      : const [];

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    _refreshTimer?.cancel();
    updater.removeListener(notifyListeners);
    updater.dispose();
    super.dispose();
  }

  // ---- launch ----

  /// Loads the accounts (call before the first frame so a returning user never sees the welcome screen).
  bool _initialPlaylistRestored = false;

  Future<void> loadAccounts() async {
    accounts = db.read(Account.all);
    for (final a in accounts) {
      final id = a.id;
      if (a.kind == AccountKind.xtream &&
          id != null &&
          !_passwords.containsKey(id)) {
        final p = await secrets.password(id);
        if (p != null) _passwords[id] = p;
      }
    }
    if (account == null) {
      final preferred = prefs.startupPlaylist;
      final validPreference = preferred == 'all'
          ? accounts.length > 1
          : accounts.any((a) => a.id.toString() == preferred);
      final saved = !_initialPlaylistRestored && validPreference
          ? preferred
          : prefs.playlist;
      if (accounts.isNotEmpty) _initialPlaylistRestored = true;
      final r = Account.restore(saved, accounts);
      allPlaylists = r.all;
      account = r.account;
      _playlistChanged(reset: false);
    } else if (!accounts.any((a) => a.id == account!.id)) {
      account = accounts.firstOrNull;
      _playlistChanged();
    } else {
      account = accounts.firstWhere(
        (a) => a.id == account!.id,
      ); // a fresh copy (an edit changed the address)
    }
    if (accounts.length < 2 && allPlaylists) {
      allPlaylists = false;
      _playlistChanged();
    }
    notifyListeners();
  }

  late final updateAppearance = UpdateAppearanceReset(prefs);

  Future<void> restoreUpdateAppearance() async {
    await updateAppearance.restoreBackup();
    notifyListeners();
  }

  late final updater = UpdateManager(
    storage: prefs.updateStorage,
    client: updateClient ?? ReleaseClient(),
    platform: updatePlatform,
    installedVersion: appVersion,
    simulationOnly: simulateUpdates,
    prepareAppearanceReset: updateAppearance.prepare,
    cancelAppearanceReset: updateAppearance.cancel,
    host: updateHost ?? NativeUpdateHost(),
    clock: _clock,
  )..addListener(notifyListeners);

  // ---- app updates (GitHub releases feed; the install itself stays manual) ----

  UpdateCheck updateCheck = UpdateCheck.idle;

  /// A version newer than the installed one that the user has not dismissed (the banner); null otherwise.
  String? get updateAvailable {
    if (!bstvUpdatesConfigured) return null;
    final v = updater.release?.version.key, cur = appVersion;
    return v == null ||
            cur == null ||
            !updater.newer ||
            !updater.showNotification
        ? null
        : v;
  }

  /// A newer version exists, dismissed or not (the settings row).
  String? get newerVersion {
    if (!bstvUpdatesConfigured) return null;
    final v = updater.release?.version.key, cur = appVersion;
    return v == null || cur == null || !updater.newer ? null : v;
  }

  /// Asks the releases feed. Automatic checks (at most one every 6 hours) respect the setting; [manual] checks always run and report.
  Future<void> checkForUpdate({bool manual = false}) async {
    await updater.check(manual: manual);
    updateCheck = updater.phase == UpdatePhase.failed
        ? UpdateCheck.failed
        : UpdateCheck.done;
    notifyListeners();
  }

  /// The in-app update on a phone: allow installs (the system screen opens when the user has not), download the APK of this phone, and hand it
  /// to the system installer, which asks to confirm. The banner shows [apkInstall] and [apkProgress]; on failure it offers the release page.
  ApkInstall apkInstall = ApkInstall.idle;
  double apkProgress = 0;

  Future<void> installUpdate(String version) async {
    await updater.install(approved: true);
  }

  void dismissUpdate() {
    unawaited(updater.remindLater());
    notifyListeners();
  }

  void setAutoCheckUpdates(bool v) {
    prefs.autoCheckUpdates = v;
    unawaited(updater.preference('automatic', v));
    notifyListeners();
  }

  /// Loads the shown playlist's data once, starts the auto-refresh and syncs the shown playlist.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    updater.start();
    if (autoRefresh) {
      _refreshTimer = Timer.periodic(
        const Duration(seconds: 60),
        (_) => _refreshTick(),
      );
    }
    if (accounts.isEmpty) await loadAccounts();
    if (account != null) await sync();
  }

  void _refreshTick() {
    if (!syncing &&
        accounts.isNotEmpty &&
        RefreshSchedule.isDue(
          hours: refreshHours,
          lastSync: lastSync,
          now: _clock(),
        )) {
      sync();
    }
  }

  // ---- playlists ----

  /// A startup choice does not change the currently browsed playlist.
  Future<void> setStartupPlaylist(String? value) async {
    if (value != null &&
        !(value == 'all' && accounts.length > 1) &&
        !accounts.any((a) => a.id.toString() == value)) {
      throw ArgumentError('Unknown startup playlist');
    }
    await prefs.saveStartupPlaylist(value);
    notifyListeners();
  }

  /// The toolbar switcher: null = all playlists.
  void selectPlaylist(Account? a) {
    if (a == null) {
      if (allPlaylists || accounts.length < 2) return;
      allPlaylists = true;
    } else {
      if (!allPlaylists && account?.id == a.id) return;
      account = a;
      allPlaylists = false;
    }
    _playlistChanged();
    notifyListeners();
  }

  void _playlistChanged({bool reset = true}) {
    prefs.playlist = allPlaylists ? 'all' : account?.id?.toString();
    if (reset) {
      selectedCategory = '__all';
      searchText = '';
    }
    favoriteKeys = {};
    loadCategories();
    loadFavorites();
    reloadContinue();
    scheduleSearch(immediate: true);
  }

  void setTab(ItemType t) {
    if (t == tab) return;
    tab = t;
    selectedCategory = '__all';
    showCategoryIndex = true;
    searchText = '';
    loadCategories();
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  void loadCategories() {
    if (!_hasPlaylist) {
      categories = [];
      return;
    }
    final aid = _scopeAccountId;
    final rows = db.read(
      (d) => d.select(
        'SELECT * FROM category WHERE type = ? AND (? IS NULL OR accountId = ?) ORDER BY accountId, id',
        [tab.name, aid, aid],
      ),
    );
    categories = categoryFilter.visibleCategories([
      for (final r in rows) Category.fromRow(r),
    ]);
    final counts = db.read(
      (d) => d.select(
        'SELECT accountId, categoryId, COUNT(*) AS n FROM item WHERE type = ? AND (? IS NULL OR accountId = ?) GROUP BY accountId, categoryId',
        [tab.name, aid, aid],
      ),
    );
    categoryCounts = {
      for (final r in counts)
        if (r['categoryId'] != null)
          allPlaylists
                  ? '${r['accountId']}|${r['categoryId']}'
                  : '${r['categoryId']}':
              r['n'] as int,
    };
  }

  void openCategoryIndex() {
    showCategoryIndex = true;
    notifyListeners();
  }

  /// In All mode a category is tagged `accountId|remoteId` (remote ids repeat across playlists); otherwise by remote id.
  String categoryTag(Category c) =>
      allPlaylists ? '${c.accountId}|${c.remoteId}' : c.remoteId;

  void selectCategory(String tag) {
    selectedCategory = tag;
    showCategoryIndex = false;
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  // ---- search ----

  void setSearchText(String t) {
    if (t == searchText) return;
    searchText = t;
    scheduleSearch();
    notifyListeners();
  }

  void setScope(SearchScope s) {
    scope = s;
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  void scheduleSearch({bool immediate = false}) {
    _searchTimer?.cancel();
    if (!_hasPlaylist) {
      results = [];
      notifyListeners();
      return;
    }
    if (immediate || searchText.isEmpty) {
      _runSearch();
    } else {
      _searchTimer = Timer(searchDebounce, _runSearch);
    }
  }

  void _runSearch() {
    final text = searchText,
        cat = selectedCategory,
        aid = _scopeAccountId,
        hide = categoryFilter;
    final info = <int, ContinueEntry>{};
    results = db.read((d) {
      final List<Item> found;
      if (text.isEmpty && cat == '__fav') {
        found = UserData.favorites(
          d,
          accountId: aid,
          type: tab,
          sortedByName: prefs.favoritesSortAZ,
        );
      } else if (text.isEmpty && cat == '__hist') {
        final entries = WatchProgress.continueEntries(
          d,
          accountId: aid,
          type: tab,
          limit: 1 << 30,
        );
        for (final e in entries) {
          if (e.item.id != null) info.putIfAbsent(e.item.id!, () => e);
        }
        found = [for (final e in entries) e.item];
      } else {
        var owner = aid;
        String? catId;
        if ((text.trim().isEmpty || scope == SearchScope.category) && !cat.startsWith('__')) {
          if (!allPlaylists) {
            catId = cat;
          } else {
            final bar = cat.indexOf('|');
            if (bar > 0) {
              owner = int.tryParse(cat.substring(0, bar));
              catId = cat.substring(bar + 1);
            }
          }
        }
        final type = scope == SearchScope.everywhere && text.isNotEmpty
            ? null
            : tab;
        found = Search.run(
          d,
          SearchRequest(
            accountId: owner,
            text: text,
            type: type,
            categoryId: catId,
            // Browsing VOD must expose every imported title, not the search cap.
            limit: text.trim().isEmpty && type != null && type != ItemType.live
                ? -1
                : 5000,
          ),
        );
      }
      final visible = hide.visible(found, d);
      // Saved favorites and resume entries retain their exact provider versions.
      return cat == '__fav' || cat == '__hist'
          ? visible
          : EntertainmentStore(d).consolidateVersions(visible);
    });
    continueInfo = info;
    notifyListeners();
  }

  /// "Remove from Continue watching" (a movie, a series): it leaves the page and the shelf until it is watched again.
  void removeFromContinue(Item item) {
    try {
      db.write(
        (d) => UserData.hideFromContinue(
          d,
          accountId: item.accountId,
          type: item.type,
          streamId: item.streamId,
        ),
      );
    } catch (_) {
      return; // the database is busy: the entry stays, the user can try again
    }
    reloadContinue();
    if (selectedCategory == '__hist') _runSearch();
  }

  /// While the Continue watching category is shown: where each title was left (by item id).
  Map<int, ContinueEntry> continueInfo = const {};

  OrganizedLibrary? _organizedLibrary;
  OrganizedLibrary? _allOrganizedLibrary;
  OrganizedLibrary get allOrganizedLibrary {
    if (_scopeAccountId == null) return organizedLibrary;
    final cached = _allOrganizedLibrary;
    if (cached != null) return cached;
    final value = db.read<OrganizedLibrary>(
      (d) => OrganizedLibrary.read(d, filter: categoryFilter),
    );
    _allOrganizedLibrary = value;
    return value;
  }

  OrganizedLibrary get organizedLibrary {
    final cached = _organizedLibrary;
    if (cached != null) return cached;
    final value = db.read<OrganizedLibrary>(
      (d) => OrganizedLibrary.read(
        d,
        accountId: _scopeAccountId,
        filter: categoryFilter,
      ),
    );
    _organizedLibrary = value;
    return value;
  }

  bool isWatchlisted(Item item) =>
      db.read((d) => LibraryOrganizer.isWatchlisted(d, item));
  T editLibrary<T>(T Function(Database) action) {
    final result = db.write((d) => action(d));
    _organizedLibrary = null;
    _allOrganizedLibrary = null;
    reloadContinue();
    return result;
  }

  void toggleWatchlist(Item item) =>
      editLibrary((d) => LibraryOrganizer.toggleWatchlist(d, item));

  // ---- favorites, continue watching ----

  bool isFavorite(Item i) => favoriteKeys.contains(
    UserData.favoriteKey(
      accountId: i.accountId,
      type: i.type,
      streamId: i.streamId,
    ),
  );

  void loadFavorites() {
    _organizedLibrary = null;
    _allOrganizedLibrary = null;
    if (!_hasPlaylist) return;
    final aid = _scopeAccountId, hide = categoryFilter;
    db.read((d) {
      favoriteKeys = UserData.favoriteKeys(d, accountId: aid);
      favoriteItems = {
        for (final t in ItemType.values)
          t: hide.visible(UserData.favorites(d, accountId: aid, type: t), d),
      };
    });
  }

  Future<void> toggleFavorite(Item i) async {
    try {
      db.write(
        (d) => UserData.toggleFavorite(
          d,
          accountId: i.accountId,
          type: i.type,
          streamId: i.streamId,
        ),
      );
    } catch (e) {
      syncMessage = describeError(e);
    }
    loadFavorites();
    if (selectedCategory == '__fav') scheduleSearch(immediate: true);
    notifyListeners();
  }

  void reloadContinue() {
    _organizedLibrary = null;
    _allOrganizedLibrary = null;
    if (!_hasPlaylist) {
      continueMovies = [];
      continueSeries = [];
      return;
    }
    final aid = _scopeAccountId, hide = categoryFilter;
    db.read((d) {
      final completed = LibraryOrganizer.watchedKeys(d);
      List<ContinueEntry> visible(ItemType t) {
        final all = WatchProgress.continueEntries(
          d,
          accountId: aid,
          type: t,
          excluded: completed,
        );
        final ok = {
          for (final i in hide.visible([for (final e in all) e.item], d)) i.id,
        };
        return [
          for (final e in all)
            if (ok.contains(e.item.id) &&
                !completed.contains(libraryKey(e.item)))
              e,
        ];
      }

      continueMovies = visible(ItemType.movie);
      continueSeries = visible(ItemType.series);
    });
    notifyListeners();
  }

  double progress(Item i) =>
      db.read(
        (d) => UserData.progress(
          d,
          accountId: i.accountId,
          type: i.type,
          streamId: i.streamId,
        ),
      ) ??
      0;

  void hiddenCategoriesChanged() {
    loadCategories();
    if (!selectedCategory.startsWith('__') &&
        !categories.any((c) => categoryTag(c) == selectedCategory)) {
      selectedCategory = '__all';
    }
    loadFavorites();
    reloadContinue();
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  // ---- sync ----

  bool hasPassword(Account a) =>
      a.kind != AccountKind.xtream ||
      a.id == null ||
      _passwords.containsKey(a.id); // "" = deliberately none

  /// Syncs the shown playlist, or every playlist one after the other in All mode.
  Future<void> sync([List<Account>? targets]) async {
    targets ??= allPlaylists ? accounts : [?account];
    lastSync = _clock(); // an attempt counts: a failing provider is not retried every minute
    final missing = targets.where((a) => !hasPassword(a)).firstOrNull;
    if (missing != null) {
      passwordPrompt = missing;
      notifyListeners();
    }
    final ready = targets.where(hasPassword).toList();
    if (ready.isEmpty) return;
    final gen = ++_syncGen;
    syncing = true;
    syncMessage = null;
    syncProgress = 0;
    notifyListeners();
    final failures = <String>[];
    for (final (index, a) in ready.indexed) {
      final share = 1 / ready.length,
          base =
              index * share; // All mode: the playlists go one after the other
      String? error;
      try {
        error = await _runner(a, _passwords[a.id] ?? '', (p) {
          final v = base + p * share;
          if (gen != _syncGen || v <= (syncProgress ?? 0)) return;
          syncProgress = v;
          notifyListeners();
        });
      } catch (e) {
        error = describeError(e);
      }
      if (gen != _syncGen) return; // a newer sync owns the UI state now
      if (error != null) {
        failures.add(ready.length > 1 ? '${a.name}: $error' : error);
      }
    }
    syncing = false;
    syncProgress = null;
    syncMessage = failures.isEmpty ? null : failures.join('; ');
    loadCategories();
    loadFavorites();
    reloadContinue();
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  Future<void> savePassword(String password, Account a) async {
    final id = a.id;
    if (id == null) return;
    try {
      await secrets.setPassword(id, password);
    } catch (e) {
      syncMessage = describeError(e);
      notifyListeners();
      return;
    }
    _passwords[id] = password;
    passwordPrompt = null;
    notifyListeners();
    await sync([a]); // saving a password must not switch the selected playlist
  }

  void dismissPasswordPrompt() {
    passwordPrompt = null;
    notifyListeners();
  }

  /// Saves a new source and starts its first sync (not awaited: the form closes at once and the status strip shows the progress).
  /// False when it could not be saved ([syncMessage] says why).
  Future<bool> addAccount(Account a, {String? password}) async {
    try {
      db.write((d) => a.insert(d));
      final id = a.id;
      if (password != null && id != null) {
        await secrets.setPassword(id, password);
        _passwords[id] = password;
      }
    } catch (e) {
      syncMessage = describeError(e);
      notifyListeners();
      return false;
    }
    await loadAccounts();
    final added = accounts.where((x) => x.id == a.id).firstOrNull;
    if (added != null && !allPlaylists && account?.id != added.id) {
      account = added;
      _playlistChanged();
    }
    unawaited(sync([?added]));
    return true;
  }

  /// Saves edits to a source (name, address, login; a new password only when given) and syncs it again.
  Future<void> updateAccount(Account a, {String? password}) async {
    final id = a.id;
    if (id == null) return;
    try {
      db.write(
        (d) => d.execute(
          'UPDATE account SET name=?, server=?, username=?, url=? WHERE id=?',
          [a.name, a.server, a.username, a.url, id],
        ),
      );
      if (password != null && password.isNotEmpty) {
        await secrets.setPassword(id, password);
        _passwords[id] = password;
      }
    } catch (e) {
      syncMessage = describeError(e);
      notifyListeners();
      return;
    }
    await loadAccounts();
    await sync([?accounts.where((x) => x.id == id).firstOrNull]);
  }

  Future<void> deleteAccount(Account a) async {
    final id = a.id;
    if (id == null) return;
    db.write((d) {
      d.execute('DELETE FROM favorite WHERE accountId = ?', [
        id,
      ]); // M3U ids are full URLs with credentials
      d.execute('DELETE FROM history WHERE accountId = ?', [id]);
      d.execute('DELETE FROM account WHERE id = ?', [id]);
    });
    if (prefs.startupPlaylist == id.toString()) {
      await prefs.saveStartupPlaylist(null);
    }
    await secrets.deletePassword(id);
    _passwords.remove(id);
    if (subscriptions.containsKey(id)) {
      subscriptions = {...subscriptions}..remove(id);
      prefs.subscriptions = subscriptions;
    }
    await loadAccounts();
    if (allPlaylists && selectedCategory.startsWith('$id|')) {
      selectedCategory = '__all';
    }
    loadCategories();
    loadFavorites();
    reloadContinue();
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  Account? accountById(int id) => accounts.where((a) => a.id == id).firstOrNull;

  // ---- playback requests ----

  /// URLs for an Xtream account: the one that owns the item/series, else the current account.
  XtreamURLs? xtreamUrls([int? accountId]) {
    final a = (accountId == null ? null : accountById(accountId)) ?? account;
    if (a == null || a.kind != AccountKind.xtream || a.id == null) return null;
    return XtreamURLs.parse(
      server: a.server ?? '',
      username: a.username ?? '',
      password: _passwords[a.id] ?? '',
    );
  }

  Uri? streamUrl(Item i) {
    final d = i.directURL;
    if (d != null) return safeStreamUrl(d);
    return xtreamUrls(i.accountId)?.stream(i.type, i.streamId, i.containerExt);
  }

  /// An M3U entry is untrusted: mpv would also open fd://, file://, edl://, memory:// ... so only network schemes pass.
  static Uri? safeStreamUrl(String s) {
    final u = Uri.tryParse(s.trim());
    if (u == null || u.host.isEmpty) return null;
    return const [
          'http',
          'https',
          'rtmp',
          'rtmps',
          'rtsp',
          'udp',
          'rtp',
          'mms',
          'mmsh',
        ].contains(u.scheme.toLowerCase())
        ? u
        : null;
  }

  /// A series (not a direct URL) opens its episode list instead of playing.
  bool opensSeries(Item i) => i.type == ItemType.series && i.directURL == null;

  /// The request for a movie, channel or direct-URL entry; null (with [passwordPrompt] or [syncMessage] set) when it cannot play.
  PlayRequest? requestFor(Item item) {
    final a = accountById(item.accountId);
    if (a != null && !hasPassword(a)) {
      passwordPrompt = a;
      notifyListeners();
      return null;
    }
    final url = streamUrl(item);
    if (url == null) {
      syncMessage = IPTVError.badConfig.description;
      notifyListeners();
      return null;
    }
    lastPlayedId = item.id;
    final live = item.type == ItemType.live;
    return PlayRequest(
      title: item.name,
      url: url,
      isLive: live,
      item: item,
      start: live ? 0 : progress(item),
      subtitle: live ? _epg.now(item)?.title : null,
    );
  }

  /// The request for an episode; remembers which episode the URL is (progress is saved as `ep:` plus the episode id).
  PlayRequest? episodeRequest(Episode e, Item series) {
    final url = xtreamUrls(series.accountId)
        ?.series(e.streamId, e.containerExt);
    if (url == null) return null;
    _episodeByUrl[url.toString()] = e;
    lastPlayedId = series.id;
    final p = db.read(
      (d) => UserData.progress(
        d,
        accountId: series.accountId,
        type: ItemType.series,
        streamId: 'ep:${e.streamId}',
      ),
    );
    return PlayRequest(
      title: series.name,
      url: url,
      isLive: false,
      item: series,
      start: p ?? 0,
      subtitle: e.title,
    );
  }

  Episode? episodeOf(PlayRequest r) => _episodeByUrl[r.url.toString()];

  /// Continue watching: the request that resumes the episode a series was left at (at its minute), or a movie at its minute. Null when
  /// the episode list is not in the cache (the series screen opens instead) or the request cannot be made.
  PlayRequest? resumeRequest(ContinueEntry e) {
    final series = e.item;
    if (series.type != ItemType.series ||
        series.directURL != null ||
        e.episodeId == null) {
      return requestFor(series);
    }
    final a = accountById(series.accountId);
    if (a != null && !hasPassword(a)) {
      passwordPrompt = a;
      notifyListeners();
      return null;
    }
    final ep = cachedEpisodes(series)
        .where((x) => x.streamId == e.episodeId)
        .firstOrNull;
    return ep == null ? null : episodeRequest(ep, series);
  }

  /// The marks of the series an episode request belongs to; null for anything that is not an episode.
  SkipMarks? skipMarksOf(PlayRequest r) {
    final series = r.item;
    if (r.isLive ||
        series == null ||
        series.type != ItemType.series ||
        episodeOf(r) == null) {
      return null;
    }
    return db.read(
      (d) => UserData.skipMarks(
        d,
        accountId: series.accountId,
        seriesId: series.streamId,
      ),
    );
  }

  /// The speed and subtitle language kept for the series of an episode request; null for anything that is not an episode.
  SeriesPrefs? seriesPrefsOf(PlayRequest r) {
    final series = r.item;
    if (r.isLive ||
        series == null ||
        series.type != ItemType.series ||
        episodeOf(r) == null) {
      return null;
    }
    return db.read(
      (d) => UserData.seriesPrefs(
        d,
        accountId: series.accountId,
        seriesId: series.streamId,
      ),
    );
  }

  void saveSeriesPrefs(PlayRequest r, SeriesPrefs prefs) {
    final series = r.item;
    if (series == null) return;
    try {
      db.write(
        (d) => UserData.saveSeriesPrefs(
          d,
          accountId: series.accountId,
          seriesId: series.streamId,
          prefs: prefs,
        ),
      );
    } catch (_) {
      // the database is busy or full: the choice holds for this episode, the next change saves again
    }
  }

  void saveSkipMarks(PlayRequest r, SkipMarks marks) {
    final series = r.item;
    if (series == null) return;
    try {
      db.write(
        (d) => UserData.saveSkipMarks(
          d,
          accountId: series.accountId,
          seriesId: series.streamId,
          marks: marks,
        ),
      );
    } catch (_) {
      // the database is busy or full: the player keeps the marks for this episode, the next marking saves again
    }
  }

  /// A downloaded file plays under the same progress key as the stream: remember which episode its (file) URL is.
  void rememberEpisode(Uri url, Episode e) => _episodeByUrl[url.toString()] = e;

  /// Starting a download of an Xtream source whose password is missing asks for it, like playing does. True when it is known.
  bool ensurePassword(int accountId) {
    final a = accountById(accountId);
    if (a == null || hasPassword(a)) return true;
    passwordPrompt = a;
    notifyListeners();
    return false;
  }

  List<Episode> cachedEpisodes(Item series) => db.read(
    (d) => [
      for (final r in d.select(
        'SELECT * FROM episode WHERE accountId = ? AND seriesId = ? ORDER BY season, number',
        [series.accountId, series.streamId],
      ))
        Episode.fromRow(r),
    ],
  );

  /// Periodic saves while playing and the final one when the player closes. Never for live. Does not redraw (every 20 s).
  final _viewingSamples = <PlayRequest, (double, DateTime)>{};
  void saveProgress(PlayRequest r, double position, double duration) {
    final item = r.item;
    if (r.isLive || item == null) return;
    final e = episodeOf(r);
    final now = DateTime.now(), before = _viewingSamples[r];
    _viewingSamples[r] = (position, now);
    if (_viewingSamples.length > 32)
      _viewingSamples.remove(_viewingSamples.keys.first);
    if (before != null && position.isFinite) {
      final elapsed = now.difference(before.$2).inMilliseconds / 1000,
          delta = position - before.$1;
      if (elapsed > 0 && elapsed <= 180 && delta > 0 && delta <= elapsed * 4) {
        try {
          db.write(
            (d) =>
                EntertainmentStore(d)
                    .addViewing(item, delta < elapsed ? delta : elapsed, now),
          );
        } catch (_) {
          /* Statistics never block playback or resume saves. */
        }
      }
    }
    try {
      db.write(
        (d) => UserData.saveProgress(
          d,
          accountId: item.accountId,
          type: item.type,
          streamId: e == null ? item.streamId : 'ep:${e.streamId}',
          position: position,
          duration: duration,
        ),
      );
    } catch (_) {
      // the database is busy or full: the next periodic save tries again
    }
  }

  // ---- EPG ----

  String? epgTitle(Item i) => _epg.now(i)?.title;
  ({EPGEntry? now, EPGEntry? next}) epgPrograms(Item i) => _epg.programs(i);

  Future<void> loadEpgNow(Item i) async {
    if (await _epg.load(
      i,
      xtreamUrls(i.accountId),
      (u) => XtreamClient(u, client: _client),
    )) {
      notifyListeners();
    }
  }

  // ---- details and episodes ----

  /// Details exist only for movies and series of an Xtream playlist (an M3U file has none).
  bool hasInfo(Item i) =>
      i.type != ItemType.live &&
      accountById(i.accountId)?.kind == AccountKind.xtream;

  Future<ItemInfo> loadInfo(Item i, {bool refresh = false}) async {
    final policy = EntertainmentStore(db.raw).settings;
    if (policy['offline'] == true || policy['refresh'] != true && !refresh)
      return cachedInfo(i) ?? ItemInfo();
    final selectedProvider = policy['metadataProvider'];
    if (selectedProvider != 'Automatic' &&
        selectedProvider != 'IPTV provider' &&
        policy['fallback'] != true)
      return cachedInfo(i) ?? ItemInfo();
    final a = accountById(i.accountId);
    if (a == null) return cachedInfo(i) ?? ItemInfo();
    if (!hasPassword(a)) throw IPTVError.badCredentials;
    _organizedLibrary = null;
    _allOrganizedLibrary = null;
    final result = await SyncService(db, client: _client).info(
      a,
      password: _passwords[a.id],
      type: i.type,
      streamId: i.streamId,
      refresh: refresh,
    );
    _organizedLibrary = null;
    _allOrganizedLibrary = null;
    notifyListeners();
    return EntertainmentStore(db.raw).effectiveInfo(i, result);
  }

  /// Whatever is cached, however old: shown at once while a fresh copy is on its way.
  ItemInfo? cachedInfo(Item i) => db.read((d) {
    final original = ItemInfoStore.cached(
      d,
      accountId: i.accountId,
      type: i.type,
      streamId: i.streamId,
      maxAge: null,
    );
    final store = EntertainmentStore(d),
        policy = store.settings,
        overrides = store.get(
          'metadata',
          '${i.accountId}:${i.type.name}:${i.streamId}',
        );
    if (original == null && overrides.isEmpty) return null;
    final allowed =
        policy['metadataProvider'] == 'Automatic' ||
        policy['metadataProvider'] == 'IPTV provider' ||
        policy['fallback'] == true;
    return ItemInfo.fromJson({
      ...?(allowed
          ? original?.toJson()
          : <String, dynamic>{
              'rating': original?.rating,
              'ratings': [for (final r in original?.ratings ?? []) r.toJson()],
            }),
      ...overrides,
    });
  });

  Future<ItemInfo> testMetadataConnection(Item item) async {
    if (EntertainmentStore(db.raw).settings['offline'] == true)
      throw StateError('Offline metadata is enabled.');
    final urls = xtreamUrls(item.accountId);
    if (urls == null || !hasInfo(item)) throw IPTVError.badConfig;
    final client = XtreamClient(urls, client: _client);
    return item.type == ItemType.movie
        ? client.vodInfo(item.streamId)
        : client.seriesInfo(item.streamId);
  }

  Future<List<Episode>> loadEpisodes(Item series) async {
    if (EntertainmentStore(db.raw).settings['offline'] == true)
      return db.read(
        (d) => [
          for (final row in d.select(
            'SELECT * FROM episode WHERE accountId=? AND seriesId=? ORDER BY season,number',
            [series.accountId, series.streamId],
          ))
            Episode.fromRow(row),
        ],
      );
    final a = accountById(series.accountId);
    if (a == null) throw IPTVError.badConfig;
    final result = await SyncService(
      db,
      client: _client,
    ).episodes(a, password: _passwords[a.id], seriesId: series.streamId);
    _organizedLibrary = null;
    _allOrganizedLibrary = null;
    notifyListeners();
    return result;
  }

  Map<String, EpisodeProgress> episodeProgress(Item series) => db.read(
    (d) => WatchProgress.episodeProgress(d, accountId: series.accountId),
  );

  // ---- preferences, backup, clearing ----

  void setRefreshHours(int h) {
    prefs.refreshHours = h;
    notifyListeners();
  }

  void setAppearance(String v) {
    prefs.appearance = v;
    notifyListeners();
  }

  /// Settings > "Sort favorites by name": the Favorites list is read again in the new order.
  void setDownloadsNewestFirst(bool value) {
    prefs.downloadsNewestFirst = value;
    notifyListeners();
  }

  void setFavoritesSortAZ(bool v) {
    prefs.favoritesSortAZ = v;
    if (selectedCategory == '__fav') scheduleSearch(immediate: true);
    notifyListeners();
  }

  void setHiddenWords(String v) {
    prefs.hiddenWords = v;
    hiddenCategoriesChanged();
  }

  String backupJson() => db.read((d) => Backup.make(d).encoded());

  /// Merges a backup file. New playlists are synced; an Xtream one has no password yet, so sync() asks for it.
  /// Throws [BackupError].
  Future<void> importBackup(Uint8List bytes) async {
    final backup = Backup.decode(bytes);
    final added = db.write(backup.merge);
    await loadAccounts();
    loadFavorites();
    reloadContinue();
    scheduleSearch(immediate: true);
    final ids = {for (final a in added) a.id};
    await sync([
      for (final a in accounts)
        if (ids.contains(a.id)) a,
    ]);
  }

  Future<void> clear(ClearKind kind) async {
    switch (kind) {
      case ClearKind.history:
        db.write((d) {
          UserData.clearHistory(d);
          d.execute('DELETE FROM library_watched');
        });
      case ClearKind.favorites:
        db.write(UserData.clearFavorites);
      case ClearKind.images:
        await onClearImages?.call();
    }
    loadFavorites();
    reloadContinue();
    scheduleSearch(immediate: true);
    notifyListeners();
  }

  /// Asks the panel again. A failed request (offline, wrong password, a panel without the field) keeps what was known.
  Future<void> refreshSubscription(Account a) async {
    final id = a.id;
    if (a.kind != AccountKind.xtream || id == null || !hasPassword(a)) return;
    final u = XtreamURLs.parse(
      server: a.server ?? '',
      username: a.username ?? '',
      password: _passwords[id] ?? '',
    );
    if (u == null) return;
    try {
      final info = await XtreamClient(u, client: _client).subscription();
      if (subscriptions[id] == info) return;
      subscriptions = {...subscriptions, id: info};
      prefs.subscriptions = subscriptions;
      notifyListeners();
    } catch (_) {}
  }

  // ---- adding a source ----

  /// Checks a new source before it is saved: Xtream must log in, an M3U link must answer with a playlist. Throws.
  Future<void> testConnection({
    required AccountKind kind,
    String server = '',
    String username = '',
    String password = '',
    String url = '',
  }) async {
    final c = _client;
    if (kind == AccountKind.xtream) {
      final u = XtreamURLs.parse(
        server: server,
        username: username,
        password: password,
      );
      if (u == null) throw IPTVError.badConfig;
      await XtreamClient(u, client: c).authenticate();
      return;
    }
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw IPTVError.badConfig;
    }
    final resp = await c
        .send(http.Request('GET', uri)..headers['Range'] = 'bytes=0-1023')
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      await resp.stream.listen(null).cancel();
      throw IPTVError.http(resp.statusCode);
    }
    final head = BytesBuilder();
    await for (final chunk in resp.stream.timeout(
      const Duration(seconds: 20),
    )) {
      head.add(chunk);
      if (head.length >= 1024) break; // a server that ignores Range must not make us read the whole list
    }
    final text = utf8
        .decode(head.takeBytes(), allowMalformed: true)
        .trimLeft()
        .replaceFirst('\u{FEFF}', '')
        .trimLeft();
    if (!text.startsWith('#EXTM3U')) throw IPTVError.badResponse;
  }
}

enum UpdateCheck { idle, checking, done, failed }

/// The in-app update on a phone: nothing running, downloading (after the install was allowed), or failed (the banner offers the release page).
enum ApkInstall { idle, downloading, failed }
