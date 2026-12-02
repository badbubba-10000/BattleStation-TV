// Appearance-only update handoff. Never calls the full factory reset.
import 'dart:convert';

import 'package:iptvmac/bstv/customization_profiles.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/core/release_update.dart';
import 'device.dart';
import 'prefs.dart';

class UpdateAppearanceReset {
  UpdateAppearanceReset(this.prefs);
  final AppPrefs prefs;
  static const pendingKey = 'updates.appearance.pending.v1';
  static const backupKey = 'updates.appearance.backup.v1';

  bool get hasBackup => prefs.updateStorage.containsKey(backupKey);

  String _snapshot() => jsonEncode({
    'profiles': prefs.customizationProfiles.encode(),
    'layout': prefs.layoutOverride?.name,
    'catalog': {for (final key in prefs.updateStorage.getKeys())
      if (key.startsWith('bstv.catalogDisplay.v1.')) key: prefs.updateStorage.getString(key)},
  });

  Future<void> _put(String key, String value) async {
    if (!await prefs.updateStorage.setString(key, value)) {
      throw StateError('Could not save update appearance recovery data.');
    }
  }

  Future<void> cancel() async {
    if (!await prefs.updateStorage.remove(pendingKey)) {
      throw StateError('Could not clear the pending appearance choice.');
    }
  }

  /// Called only after validation, immediately before installer handoff.
  Future<void> prepare(UpdateVersion from, UpdateVersion target) async {
    if (target.compareTo(from) <= 0) {
      throw StateError('Appearance reset requires a newer update.');
    }
    await _put(pendingKey, jsonEncode({
      'from': from.key,
      'target': target.key,
      'snapshot': _snapshot(),
    }));
  }

  /// Run before the first UI frame. An old-version or unexpected-version
  /// launch invalidates the request; only the exact selected build can use it.
  Future<bool> applyPending(String? runningVersion) async {
    final raw = prefs.updateStorage.getString(pendingKey);
    if (raw == null || runningVersion == null) return false;
    final Map<String, dynamic> request;
    try {
      request = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final running = UpdateVersion.parse(runningVersion);
      final target = UpdateVersion.parse(request['target'] as String);
      final from = UpdateVersion.parse(request['from'] as String);
      if (running.compareTo(target) != 0 || target.compareTo(from) <= 0) {
        await cancel();
        return false;
      }
      _decode(request['snapshot'] as String);
    } on FormatException {
      await cancel();
      return false;
    } on TypeError {
      await cancel();
      return false;
    }
    // Preserve the actual appearance at the time of the reset too. This
    // includes any edits made while the system installer was open.
    final before = _snapshot();
    await _put(backupKey, before);
    // Consume before applying to prevent an interrupted operation from
    // repeatedly resetting appearance on future launches. Backup is retained.
    await cancel();
    try {
      await prefs.saveCustomizationProfiles(
        CustomizationProfiles.initial(BstvThemePackage.defaults()),
      );
      await prefs.saveLayoutOverride(null);
      await _restoreCatalog(const {});
    } catch (_) {
      await _restore(before);
      rethrow;
    }
    return true;
  }

  (CustomizationProfiles, DeviceLayoutProfile?) _decode(String raw) {
    final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final profiles = CustomizationProfiles.decode(data['profiles'] as String);
    final layout = data['layout'] == null
        ? null
        : DeviceLayoutProfile.values.byName(data['layout'] as String);
    return (profiles, layout);
  }

  Future<void> _restore(String raw) async {
    final (profiles, layout) = _decode(raw);
    await prefs.saveCustomizationProfiles(profiles);
    await prefs.saveLayoutOverride(layout);
    final data = jsonDecode(raw) as Map;
    await _restoreCatalog(data['catalog'] as Map? ?? const {});
  }

  Future<void> _restoreCatalog(Map values) async {
    final storage = prefs.updateStorage;
    for (final key in storage.getKeys().where((k) => k.startsWith('bstv.catalogDisplay.v1.'))) {
      if (!await storage.remove(key)) throw StateError('Could not clear catalog layout.');
    }
    for (final entry in values.entries) {
      if (entry.key is String && (entry.key as String).startsWith('bstv.catalogDisplay.v1.') && entry.value is String) {
        if (!await storage.setString(entry.key as String, entry.value as String)) throw StateError('Could not restore catalog layout.');
      }
    }
  }

  Future<void> restoreBackup() async {
    final raw = prefs.updateStorage.getString(backupKey);
    if (raw == null) throw StateError('No previous appearance backup.');
    final before = _snapshot();
    _decode(raw);
    try {
      await _restore(raw);
    } catch (_) {
      await _restore(before);
      rethrow;
    }
  }
}
