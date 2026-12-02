import 'evolution_art_archive.dart';

import 'package:iptvmac/bstv/background_assets.dart';

import 'evolution_archive.dart';

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:iptvmac/app/library_model.dart';
import 'package:iptvmac/bstv/theme_package.dart';
import 'package:iptvmac/core/backup.dart';
import 'package:iptvmac/core/models.dart';

/// Portable encrypted backup; credentials are never exported as clear text.
/// Uses a fixed, bounded KDF configuration and an authenticated version tag.
class RecoveryBackup {
  static const maxBytes = 16000000;
  static const _format = 'tv-recovery-v1';
  static final _aad = utf8.encode(_format);
  static final _cipher = AesGcm.with256bits();
  static List<int> _random(int length) {
    final random = Random.secure();
    return List.generate(length, (_) => random.nextInt(256));
  }

  static Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);

  static Future<Uint8List> seal(
    Map<String, dynamic> content,
    String password,
  ) async {
    if (password.length < 12 || password.length > 256) {
      throw const FormatException(
        'Use a backup password of 12–256 characters.',
      );
    }
    final payload = utf8.encode(jsonEncode(content));
    if (payload.length > Backup.maxBytes) throw BackupError.tooLarge;
    final salt = _random(16);
    final box = await _cipher.encrypt(
      payload,
      secretKey: await _key(password, salt),
      nonce: _random(12),
      aad: _aad,
    );
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': _format,
          'salt': base64Encode(salt),
          'nonce': base64Encode(box.nonce),
          'mac': base64Encode(box.mac.bytes),
          'data': base64Encode(box.cipherText),
        }),
      ),
    );
  }

  static Future<Map<String, dynamic>> open(
    Uint8List bytes,
    String password,
  ) async {
    if (bytes.length > maxBytes) throw BackupError.tooLarge;
    if (password.isEmpty || password.length > 256) throw BackupError.invalid;
    final j = jsonDecode(utf8.decode(bytes));
    if (j is! Map || j['format'] != _format) throw BackupError.invalid;
    List<int> part(String key, int length) {
      final result = base64Decode(j[key] as String);
      if (result.length != length) throw BackupError.invalid;
      return result;
    }

    final salt = part('salt', 16);
    final nonce = part('nonce', 12);
    final mac = part('mac', 16);
    final data = base64Decode(j['data'] as String);
    if (data.length > Backup.maxBytes) throw BackupError.tooLarge;
    final plaintext = await _cipher.decrypt(
      SecretBox(data, nonce: nonce, mac: Mac(mac)),
      secretKey: await _key(password, salt),
      aad: _aad,
    );
    final content = jsonDecode(utf8.decode(plaintext));
    if (content is! Map<String, dynamic> || content['version'] != 1) {
      throw BackupError.invalid;
    }
    return content;
  }

  static Future<Map<String, dynamic>> capture(
    LibraryModel model, {
    required bool appearance,
    required bool accounts,
    required bool favorites,
    required bool history,
    required bool collections,
    required bool passwords,
    BackgroundAssets? assets,
  }) async {
    if (model.syncing)
      throw StateError('Wait until playlist refresh finishes.');
    final content = <String, dynamic>{
      'version': 1,
      'created': DateTime.now().toUtc().toIso8601String(),
    };
    if (appearance) content['theme'] = model.prefs.bstvTheme.encode();
    content['entertainment'] = EvolutionArchive.capture(
      model,
      appearance: appearance,
      accounts: accounts,
      history: history,
      collections: collections,
    );
    content['entertainmentArtwork'] = await EvolutionArtArchive.capture(
      Map<String, dynamic>.from(content['entertainment'] as Map),
      assets,
    );
    if (accounts) {
      final snapshot = model.db.read(Backup.make);
      final list = <Map<String, dynamic>>[];
      final current = model.db.read(Account.all);
      for (final p in snapshot.playlists) {
        final j = p.toJson();
        if (!favorites) j['favorites'] = [];
        if (!history) j['history'] = [];
        if (!collections) j.remove('library');
        if (passwords && p.kind == AccountKind.xtream) {
          final a = current.firstWhere(p.isSource);
          final password = await model.secrets.password(a.id!);
          if (password != null) j['password'] = password;
        }
        list.add(j);
      }
      content['library'] = {...snapshot.toJson(), 'playlists': list};
    }
    return content;
  }

  /// Validate all selected inputs before modifying data. Library restore merges
  /// existing records and never deletes them; credentials are explicitly opted in.
  static Future<void> restore(
    LibraryModel model,
    Map<String, dynamic> content, {
    required bool appearance,
    required bool accounts,
    required bool favorites,
    required bool history,
    required bool collections,
    required bool passwords,
    BackgroundAssets? assets,
  }) async {
    if (model.syncing)
      throw StateError('Wait until playlist refresh finishes.');
    final evolution = content['entertainment'];
    EvolutionArchive.validate(
      evolution,
      content['library'] is Map
          ? ((content['library'] as Map)['playlists'] as List).length
          : 0,
    );
    final theme = appearance && content['theme'] != null
        ? BstvThemePackage.decode(content['theme'] as String)
        : null;
    final artwork = await EvolutionArtArchive.validate(
      content['entertainmentArtwork'],
    );
    if (collections && artwork.isNotEmpty && assets == null)
      throw const FormatException(
        'Artwork service is unavailable for restore.',
      );
    Backup? backup;
    final credentials = <(BackupPlaylist, String)>[];
    if (accounts && content['library'] != null) {
      final source = Map<String, dynamic>.from(content['library'] as Map);
      final list = <Map<String, dynamic>>[];
      for (final value in source['playlists'] as List) {
        final j = Map<String, dynamic>.from(value as Map);
        if (!favorites) j['favorites'] = [];
        if (!history) j['history'] = [];
        if (!collections) j.remove('library');
        final password = j.remove('password');
        if (passwords && password != null) {
          if (password is! String || password.length > 8192)
            throw BackupError.invalid;
          credentials.add((BackupPlaylist.fromJson(j), password));
        }
        list.add(j);
      }
      source['playlists'] = list;
      backup = Backup.decode(
        Uint8List.fromList(utf8.encode(jsonEncode(source))),
      );
    }
    if (collections && artwork.isNotEmpty) await assets!.install(artwork);
    if (backup != null) {
      model.db.write(backup.merge);
      final current = model.db.read(Account.all);
      for (final entry in credentials) {
        final a = current.firstWhere(entry.$1.isSource);
        // Do not replace a previously saved working password.
        if (await model.secrets.password(a.id!) == null) {
          await model.secrets.setPassword(a.id!, entry.$2);
        }
      }
      await model.loadAccounts();
      model.loadFavorites();
      model.reloadContinue();
      model.scheduleSearch(immediate: true);
    }
    if (evolution is Map)
      EvolutionArchive.restore(
        model,
        Map<String, dynamic>.from(evolution),
        backup,
        appearance: appearance,
        history: history,
        collections: collections,
      );
    if (theme != null) await model.applyBstvTheme(theme);
  }
}
