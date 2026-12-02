import 'package:iptvmac/core/entertainment_evolution.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/core/backup.dart';

import 'library_model.dart';

/// Added inside the existing authenticated encrypted backup, never a theme export.
abstract final class EvolutionArchive {
  static Map<String, dynamic> capture(
    LibraryModel model, {
    required bool appearance,
    required bool accounts,
    required bool history,
    required bool collections,
  }) {
    final store = EntertainmentStore(model.db.raw),
        sources = model.db.read(Backup.make).playlists,
        current = model.db.read(Account.all);
    final owners = <String, int>{};
    for (final (index, source) in sources.indexed) {
      final account = current.where(source.isSource).firstOrNull;
      if (account != null) owners['${account.id}'] = index;
    }
    final groups = {
      for (final row in model.db.raw.select(
        'SELECT id,accountId FROM library_collection',
      ))
        row['id'] as String: row['accountId'] as int,
    };
    final records = <Map<String, dynamic>>[];
    for (final row in store.exportState()) {
      final kind = row['kind'] as String, id = row['id'] as String;
      if (kind == 'settings' && appearance ||
          kind == 'request' && collections) {
        records.add(row);
        continue;
      }
      if (!accounts) continue;
      final allowed = kind == 'activity' ? history : collections;
      if (!allowed) continue;
      final owner = kind == 'group'
          ? groups[id]
          : kind == 'initialization'
          ? int.tryParse(id)
          : int.tryParse(id.split(':').first);
      if (owner != null && owners.containsKey('$owner'))
        records.add({...row, 'owner': owner});
    }
    return {
      'version': 1,
      'owners': accounts ? owners : <String, int>{},
      'records': records,
    };
  }

  static void validate(Object? value, int playlists) {
    if (value == null) return;
    if (value is! Map ||
        value['version'] != 1 ||
        value['owners'] is! Map ||
        value['records'] is! List)
      throw const FormatException('Invalid entertainment archive.');
    for (final entry in (value['owners'] as Map).entries) {
      if (int.tryParse('${entry.key}') == null ||
          entry.value is! int ||
          entry.value < 0 ||
          entry.value >= playlists)
        throw const FormatException('Invalid archive playlist reference.');
    }
    EntertainmentStore.validateState(value['records']);
    for (final row in value['records'] as List) {
      if (row['owner'] != null &&
          !(value['owners'] as Map).containsKey('${row['owner']}'))
        throw const FormatException('Unknown archive owner.');
    }
  }

  static void restore(
    LibraryModel model,
    Map<String, dynamic> value,
    Backup? backup, {
    required bool appearance,
    required bool history,
    required bool collections,
  }) {
    final accounts = model.db.read(Account.all), owners = <int, int>{};
    if (backup != null) {
      for (final entry in (value['owners'] as Map).entries) {
        final source = backup.playlists[entry.value as int],
            account = accounts.where(source.isSource).firstOrNull;
        if (account != null) owners[int.parse('${entry.key}')] = account.id!;
      }
    }
    model.editLibrary((db) {
      final store = EntertainmentStore(db), groupIds = <String, String>{};
      for (final row in value['records'] as List) {
        if (row['kind'] != 'group') continue;
        final account = owners[row['owner']];
        if (account == null) continue;
        final id = row['id'] as String;
        final original = db.select(
          'SELECT accountId FROM library_collection WHERE id=?',
          [id],
        );
        final mapped =
            original.isNotEmpty && original.first['accountId'] == account
            ? id
            : '$account:$id';
        if (db.select(
          'SELECT 1 FROM library_collection WHERE id=? AND accountId=?',
          [mapped, account],
        ).isNotEmpty)
          groupIds['${row['owner']}:$id'] = mapped;
      }
      for (final row in value['records'] as List) {
        final kind = row['kind'] as String;
        var id = row['id'] as String;
        final data = Map<String, dynamic>.from(row['data'] as Map);
        if (kind == 'settings') {
          if (appearance) store.put(kind, id, data);
          continue;
        }
        if (kind == 'request') {
          if (collections) store.put(kind, id, data);
          continue;
        }
        final account = owners[row['owner']];
        if (account == null || (kind == 'activity' ? !history : !collections))
          continue;
        if (kind == 'group') {
          final mapped = groupIds['${row['owner']}:$id'];
          if (mapped == null) continue;
          id = mapped;
          final parent = data['parent'];
          if (parent is String && parent.isNotEmpty)
            data['parent'] = groupIds['${row['owner']}:$parent'] ?? '';
          store.configureGroup(id, data);
          continue;
        }
        if (kind == 'initialization') {
          id = '$account';
        } else {
          final colon = id.indexOf(':');
          if (colon < 0) continue;
          id = '$account${id.substring(colon)}';
          if (kind == 'activity' && data['key'] is String) {
            final key = data['key'] as String;
            data['key'] = '$account${key.substring(key.indexOf(':'))}';
          }
        }
        store.put(kind, id, data);
      }
    });
  }
}
