// Modified for BattleStation TV, 2026-11-22. See BSTV-NOTICE.md.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/bstv/dashboard_model.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/bstv/customization_profiles.dart';
import 'package:iptvmac/core/subscription_info.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The small settings (same keys as the Apple apps' UserDefaults) and the recent searches (local only, newest first).
class AppPrefs {
  SharedPreferences get updateStorage => _p;

  bool get autoPreviewSelectedChannels =>
      _p.getBool('bstv.autoPreviewSelectedChannels') ?? false;
  set autoPreviewSelectedChannels(bool value) =>
      _p.setBool('bstv.autoPreviewSelectedChannels', value);
  bool get keepLiveGuideOpen => _p.getBool('bstv.keepLiveGuideOpen') ?? false;
  set keepLiveGuideOpen(bool value) =>
      _p.setBool('bstv.keepLiveGuideOpen', value);
  AppPrefs(this._p);
  final SharedPreferences _p;

  static const _layoutOverrideKey = 'bstv.deviceLayoutOverride.v1';
  DeviceLayoutProfile? get layoutOverride {
    final raw = _p.getString(_layoutOverrideKey);
    for (final profile in DeviceLayoutProfile.values) {
      if (profile.name == raw) return profile;
    }
    return null;
  }

  DeviceLayoutProfile automaticLayout(double shortestSide) =>
      detectedLayoutProfile ??
      classifyLayoutProfile(
        desktop: isDesktop,
        television: isTelevision,
        shortestSideDp: shortestSide,
      );
  DeviceLayoutProfile effectiveLayout(double shortestSide) =>
      layoutOverride ?? automaticLayout(shortestSide);
  bool useStreamingLayout(double shortestSide) {
    final interface = bstvTheme.interface;
    if (interface.presentation == 'streaming') return true;
    if (isTelevision && interface.presentation != 'classic') return true;
    if (interface.presentation != 'adaptive' ||
        interface.navigation != 'adaptive')
      return false;
    final profile = effectiveLayout(shortestSide);
    return profile == DeviceLayoutProfile.phone ||
        profile == DeviceLayoutProfile.television;
  }

  DashboardDevice dashboardLayoutDevice(double width, double shortestSide) {
    // Keep the old adaptive behavior for embedded/test hosts without detection.
    if (detectedLayoutProfile == null &&
        layoutOverride == null &&
        !isDesktop &&
        !isTelevision) {
      return dashboardDevice(width);
    }
    return switch (effectiveLayout(shortestSide)) {
      DeviceLayoutProfile.phone => DashboardDevice.phone,
      DeviceLayoutProfile.tablet => DashboardDevice.tablet,
      _ => DashboardDevice.desktop,
    };
  }

  String get _profileNamespace {
    final selected = layoutOverride;
    return selected == null || selected == automaticLayout(0)
        ? ''
        : '.${selected.name}';
  }

  static const _profilesKey = 'bstv.profiles.v2';
  CustomizationProfiles? _migratedProfiles;
  final _legacyHistoryKeys = <String, String>{};

  /// Recover all old device pools without deleting their rollback records.
  /// A layout override never chooses the appearance after this migration.
  CustomizationProfiles _recoverLegacyProfiles() {
    if (_migratedProfiles != null) return _migratedProfiles!;
    CustomizationProfiles? read(String key) {
      try {
        final raw = _p.getString(key);
        return raw == null ? null : CustomizationProfiles.decode(raw);
      } catch (_) {
        return null;
      }
    }

    var selectedKey = 'bstv.profiles.v1$_profileNamespace';
    var selected = read(selectedKey);
    if (selected == null) {
      selectedKey = 'bstv.profiles.v1';
      selected = read(selectedKey);
    }
    selected ??= CustomizationProfiles.initial(_legacyTheme);
    final profiles = [...selected.profiles];
    final selectedSuffix = selectedKey.substring('bstv.profiles.v1'.length);
    for (final profile in profiles) {
      _legacyHistoryKeys[profile.id] =
          'bstv.previousInterface.v1$selectedSuffix.${profile.id}';
    }
    for (final suffix in ['', '.phone', '.tablet', '.desktop', '.television']) {
      final key = 'bstv.profiles.v1$suffix';
      if (key == selectedKey) continue;
      final old = read(key);
      if (old == null) continue;
      for (final profile in old.profiles) {
        final name =
            '${profile.name} (${suffix.isEmpty ? 'Automatic' : suffix.substring(1)} legacy)';
        var recovered = profiles.length;
        while (profiles.any((p) => p.id == 'recovered-$recovered')) {
          recovered++;
        }
        _legacyHistoryKeys['recovered-$recovered'] =
            'bstv.previousInterface.v1$suffix.${profile.id}';
        profiles.add(
          CustomizationProfile(
            id: 'recovered-$recovered',
            name: name.length > 60 ? name.substring(0, 60) : name,
            theme: profile.theme,
          ),
        );
      }
    }
    return _migratedProfiles = CustomizationProfiles(
      activeId: selected.activeId,
      defaultId: selected.defaultId,
      profiles: profiles,
    );
  }

  Future<void> migrateAppearanceProfiles() async {
    if (_p.containsKey(_profilesKey)) return;
    if (_p.getKeys().any(
      (key) => key == 'bstv.profiles.v1' || key.startsWith('bstv.profiles.v1.'),
    )) {
      final profiles = customizationProfiles;
      for (final profile in profiles.profiles) {
        final old = _p.getString(
          _legacyHistoryKeys[profile.id] ??
              'bstv.previousInterface.v1$_profileNamespace.${profile.id}',
        );
        if (old != null && !await _p.setString(_historyKey(profile.id), old))
          throw StateError('Could not migrate layout history');
      }
      await saveCustomizationProfiles(profiles);
    }
  }

  Future<void> saveLayoutOverride(DeviceLayoutProfile? profile) async {
    while (_interfaceWrite != null) {
      try {
        await _interfaceWrite;
      } catch (_) {}
    }
    await migrateAppearanceProfiles();
    await saveCustomizationProfiles(customizationProfiles);
    final previous = _p.getString(_layoutOverrideKey);
    try {
      final saved = profile == null
          ? await _p.remove(_layoutOverrideKey)
          : await _p.setString(_layoutOverrideKey, profile.name);
      if (!saved) throw StateError('Could not save device layout');
    } catch (_) {
      if (previous == null) {
        await _p.remove(_layoutOverrideKey);
      } else {
        await _p.setString(_layoutOverrideKey, previous);
      }
      rethrow;
    }
  }

  String? _profileSource;
  CustomizationProfiles? _profileCache;
  CustomizationProfiles get customizationProfiles {
    final saved = _p.getString(_profilesKey);
    if (saved != null) {
      if (saved == _profileSource && _profileCache != null)
        return _profileCache!;
      try {
        final profiles = CustomizationProfiles.decode(saved);
        _profileSource = saved;
        _profileCache = profiles;
        return profiles;
      } catch (_) {}
    }
    return _recoverLegacyProfiles();
  }

  BstvThemePackage get bstvTheme => customizationProfiles.active.theme;
  BstvThemePackage get _legacyTheme {
    try {
      final saved = _p.getString('bstv.appearanceTheme.v1');
      if (saved != null) return BstvThemePackage.decode(saved);
    } catch (_) {
      /* Corrupt stored theme safely falls back to defaults. */
    }
    if (!_p.containsKey('appearance')) return BstvThemePackage.defaults();
    return BstvThemePackage(
      appearance: _p.getString('appearance') ?? 'dark',
      accentArgb: BstvThemePackage.legacyAccent,
      dashboardOrder: BstvThemePackage.defaultOrder,
      hiddenWidgets: const [],
    );
  }

  set bstvTheme(BstvThemePackage value) {
    final next = customizationProfiles.updateActive(
      BstvThemePackage.decode(value.encode()),
    );
    _p.setString(_profilesKey, next.encode());
  }

  String _historyKey(String profile) => 'bstv.previousInterface.v2.$profile';
  BstvThemePackage? get previousInterface {
    try {
      final s = _p.getString(_historyKey(customizationProfiles.activeId));
      return s == null ? null : BstvThemePackage.decode(s);
    } catch (_) {
      return null;
    }
  }

  Future<void>? _interfaceWrite;
  Future<void> saveBstvTheme(BstvThemePackage value) async {
    final validated = BstvThemePackage.decode(value.encode()),
        profileId = customizationProfiles.activeId;
    while (_interfaceWrite != null) {
      try {
        await _interfaceWrite;
      } catch (_) {}
    }
    final operation = () async {
      final previous = customizationProfiles.profiles
          .firstWhere((p) => p.id == profileId)
          .theme
          .encode();
      final key = _historyKey(profileId),
          oldHistory = _p.getString(_historyKey(profileId));
      if (!await _p.setString(key, previous))
        throw StateError('Could not preserve previous layout');
      try {
        final pool = customizationProfiles;
        if (!pool.profiles.any((p) => p.id == profileId))
          throw StateError('Profile was removed');
        await saveCustomizationProfiles(
          CustomizationProfiles(
            activeId: pool.activeId,
            defaultId: pool.defaultId,
            profiles: [
              for (final profile in pool.profiles)
                profile.id == profileId
                    ? CustomizationProfile(
                        id: profile.id,
                        name: profile.name,
                        theme: validated,
                      )
                    : profile,
            ],
          ),
        );
      } catch (_) {
        if (oldHistory == null) {
          await _p.remove(key);
        } else {
          await _p.setString(key, oldHistory);
        }
        rethrow;
      }
    }();
    _interfaceWrite = operation;
    try {
      await operation;
    } finally {
      if (identical(_interfaceWrite, operation)) _interfaceWrite = null;
    }
  }

  Future<void> saveCustomizationProfiles(CustomizationProfiles value) async {
    final encoded = CustomizationProfiles.decode(value.encode()).encode();
    final previous = _p.getString(_profilesKey);
    try {
      if (!await _p.setString(_profilesKey, encoded))
        throw StateError('Could not save customization');
    } catch (_) {
      if (previous == null) {
        await _p.remove(_profilesKey);
      } else {
        await _p.setString(_profilesKey, previous);
      }
      rethrow;
    }
  }

  bool get downloadsNewestFirst => _p.getBool('downloads.newestFirst') ?? true;
  set downloadsNewestFirst(bool value) =>
      _p.setBool('downloads.newestFirst', value);

  static const recentLimit = 8;

  String? get playlist => _p.getString('playlist'); // "all" or an account id
  set playlist(String? v) =>
      v == null ? _p.remove('playlist') : _p.setString('playlist', v);

  /// Null means reopen the last used playlist; otherwise use an account id or all.
  String? get startupPlaylist => _p.getString('playlist.startup');

  Future<void> saveStartupPlaylist(String? value) async {
    final saved = value == null
        ? await _p.remove('playlist.startup')
        : await _p.setString('playlist.startup', value);
    if (!saved) throw StateError('Could not save startup playlist');
  }

  /// The last subscription answers of the Xtream panels by playlist id, kept so a date shows at once and offline.
  Map<int, SubscriptionInfo> get subscriptions {
    try {
      final raw = jsonDecode(_p.getString('subscriptions') ?? '{}');
      return {
        if (raw is Map)
          for (final e in raw.entries)
            if (int.tryParse('${e.key}') case final id? when e.value is Map)
              id: SubscriptionInfo.fromJson(
                (e.value as Map).cast<String, Object?>(),
              ),
      };
    } catch (_) {
      return {};
    }
  }

  set subscriptions(Map<int, SubscriptionInfo> v) => _p.setString(
    'subscriptions',
    jsonEncode({for (final e in v.entries) '${e.key}': e.value.toJson()}),
  );

  /// Asking github.com now and then whether a newer APK is out (the Mac app has the same switch).
  bool get autoCheckUpdates => _p.getBool('autoCheckUpdates') ?? true;
  set autoCheckUpdates(bool v) => _p.setBool('autoCheckUpdates', v);

  int get updateCheckedAt =>
      _p.getInt('updateCheckedAt') ?? 0; // milliseconds since the epoch
  set updateCheckedAt(int v) => _p.setInt('updateCheckedAt', v);

  /// The newest Android version the feed named, and the one whose banner the user closed.
  String? get latestAndroid => _p.getString('latestAndroid');
  set latestAndroid(String? v) =>
      v == null ? _p.remove('latestAndroid') : _p.setString('latestAndroid', v);
  String? get dismissedAndroid => _p.getString('dismissedAndroid');
  set dismissedAndroid(String? v) => v == null
      ? _p.remove('dismissedAndroid')
      : _p.setString('dismissedAndroid', v);

  int get refreshHours =>
      _p.getInt('refreshHours') ?? 0; // 0 = only when the app opens
  set refreshHours(int v) => _p.setInt('refreshHours', v);

  String get hiddenWords => _p.getString('hiddenCategoryWords') ?? '';
  set hiddenWords(String v) => _p.setString('hiddenCategoryWords', v);

  bool get favoritesSortAZ => _p.getBool('favoritesSortAZ') ?? false;
  set favoritesSortAZ(bool v) => _p.setBool('favoritesSortAZ', v);

  String get appearance => bstvTheme.appearance;
  set appearance(String v) {
    if (_profileNamespace.isEmpty) _p.setString('appearance', v);
    final previous = bstvTheme;
    bstvTheme = BstvThemePackage(
      appearance: v,
      accentArgb: previous.accentArgb,
      dashboardOrder: previous.dashboardOrder,
      hiddenWidgets: previous.hiddenWidgets,
      layouts: previous.layouts,
      editor: previous.editor,
      interface: previous.interface,
      colors: previous.colors,
      backgrounds: previous.backgrounds,
    );
  }

  ThemeMode get themeMode => switch (appearance) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  List<String> get recents => _p.getStringList('recentSearches') ?? const [];

  void addRecent(String term) {
    final t = term.trim();
    if (t.length < 2) return;
    _p.setStringList(
      'recentSearches',
      [
        t,
        ...recents.where((r) => r.toLowerCase() != t.toLowerCase()),
      ].take(recentLimit).toList(),
    );
  }

  void removeRecent(String term) => _p.setStringList('recentSearches', [
    for (final r in recents)
      if (r != term) r,
  ]);
  void clearRecents() => _p.remove('recentSearches');

  // Discovery filters are stored locally and scoped to the selected playlist.
  // Each app has its own SharedPreferences namespace, so editions stay separate.
  String _discoveryFiltersKey(String scope) {
    final safe = RegExp(r'^(?:all|[0-9]{1,12})$').hasMatch(scope)
        ? scope
        : 'all';
    return 'bstv.discovery.savedFilters.v1.$safe';
  }

  List<Map<String, dynamic>> savedDiscoveryFilters(String scope) {
    final raw = _p.getString(_discoveryFiltersKey(scope));
    if (raw == null || raw.length > 128 * 1024) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final value in decoded.take(20))
          if (value is Map &&
              value['id'] is String &&
              value['name'] is String &&
              value['filter'] is Map)
            <String, dynamic>{
              'id': (value['id'] as String).substring(
                0,
                ((value['id'] as String).length > 64
                    ? 64
                    : (value['id'] as String).length),
              ),
              'name': (value['name'] as String).trim().substring(
                0,
                ((value['name'] as String).trim().length > 40
                    ? 40
                    : (value['name'] as String).trim().length),
              ),
              'filter': Map<String, dynamic>.from(value['filter'] as Map),
            },
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveDiscoveryFilter(
    String scope,
    Map<String, dynamic> entry,
  ) async {
    final id = entry['id'];
    final name = entry['name'];
    final filter = entry['filter'];
    if (id is! String ||
        id.isEmpty ||
        id.length > 64 ||
        name is! String ||
        name.trim().isEmpty ||
        name.trim().length > 40 ||
        filter is! Map) {
      throw const FormatException('Invalid saved discovery filter.');
    }
    final filters = savedDiscoveryFilters(scope)
        .where((f) => f['id'] != id)
        .toList();
    filters.add({
      'id': id,
      'name': name.trim(),
      'filter': Map<String, dynamic>.from(filter),
    });
    if (filters.length > 20) filters.removeAt(0);
    if (!await _p.setString(_discoveryFiltersKey(scope), jsonEncode(filters))) {
      throw StateError('Could not save discovery filter.');
    }
  }

  Future<void> deleteDiscoveryFilter(String scope, String id) async {
    final filters = savedDiscoveryFilters(scope)
        .where((f) => f['id'] != id)
        .toList();
    if (!await _p.setString(_discoveryFiltersKey(scope), jsonEncode(filters))) {
      throw StateError('Could not delete discovery filter.');
    }
  }
}
