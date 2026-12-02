import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/models.dart';
import 'package:iptvmac/downloads/download_engine.dart';
import 'package:iptvmac/downloads/download_storage.dart';
import 'package:iptvmac/downloads/downloads_model.dart';

import 'fake_download_engine.dart';

class SafStorage extends DownloadStorage {
  SafStorage(File config, String internal)
    : super(config: config, internal: internal);
  final files = <String, int>{};
  bool denied = false;
  @override
  Future<void> load() async {}
  @override
  Future<StorageStatus> validate(String path, {int requiredBytes = 0}) async {
    if (denied) throw const StorageFailure('Permission revoked');
    return const StorageStatus(name: 'Synthetic SAF tree', freeBytes: 1 << 40);
  }

  @override
  Future<int?> size(String path) async => files[path];
  @override
  Future<void> delete(String path, String? ownedName) async {
    if (denied) throw const StorageFailure('Permission revoked');
    files.remove(path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('storage-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          DownloadStorage.channel,
          (call) async => {'freeBytes': 1 << 40},
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DownloadStorage.channel, null);
    temp.deleteSync(recursive: true);
  });
  DownloadStorage storage() => DownloadStorage(
    config: File('${temp.path}/destinations.json'),
    internal: '${temp.path}/internal',
  );
  DownloadsModel model(DownloadStorage storage, FakeDownloadEngine engine) =>
      DownloadsModel(
        engine: engine,
        store: File('${temp.path}/downloads.json'),
        dir: storage.internal,
        storage: storage,
        resolveUrl: (_) => Uri.parse('https://provider.invalid/synthetic.mp4'),
      );
  Future<void> add(
    DownloadsModel m, {
    bool episode = false,
    String id = '1',
  }) async {
    expect(
      await m.add(
        accountId: 1,
        type: episode ? ItemType.series : ItemType.movie,
        streamId: id,
        episodeId: episode ? 'episode-$id' : null,
        title: 'Synthetic title',
        ext: 'mp4',
      ),
      AddResult.started,
    );
  }

  test('movie and series destinations persist independently without relocating old media', () async {
    final s = storage();
    final movies = Directory('${temp.path}/usb-movies')..createSync();
    final series = Directory('${temp.path}/sd-series')..createSync();
    await s.choose(false, movies.path);
    await s.choose(true, series.path);
    final reopened = storage();
    await reopened.load();
    expect(reopened.movies, movies.path);
    expect(reopened.series, series.path);
    final engine = FakeDownloadEngine();
    final active = model(reopened, engine);
    addTearDown(active.dispose);
    await active.load();
    await add(active);
    final old = active.entries.single.path;
    engine.complete(engine.lastId);
    await add(active, episode: true);
    expect(active.entries.last.path, startsWith(series.path));
    await reopened.choose(false, null);
    expect(active.entries.first.path, old);
    expect(File(old).existsSync(), isTrue);
  });
  test('disconnected explicit destination fails without creating it or falling back', () async {
    final s = storage()..movies = '${temp.path}/missing-drive';
    final engine = FakeDownloadEngine();
    final active = model(s, engine);
    addTearDown(active.dispose);
    await active.load();
    expect(
      await active.add(
        accountId: 1,
        type: ItemType.movie,
        streamId: '1',
        title: 'Title',
        ext: 'mp4',
      ),
      AddResult.refused,
    );
    expect(engine.jobs, isEmpty);
    expect(Directory(s.movies!).existsSync(), isFalse);
    expect(active.storageError, contains('disconnected'));
  });
  test(
    'failed folder selection preserves the previous stored selection',
    () async {
      final s = storage();
      final valid = Directory('${temp.path}/valid')..createSync();
      await s.choose(false, valid.path);
      await expectLater(
        s.choose(false, '${temp.path}/missing'),
        throwsA(isA<StorageFailure>()),
      );
      final reloaded = storage();
      await reloaded.load();
      expect(reloaded.movies, valid.path);
    },
  );
  test('SAF completion, restart reconciliation, pause limitation and individual deletion', () async {
    final s = SafStorage(
      File('${temp.path}/dest.json'),
      '${temp.path}/internal',
    )..movies = 'content://synthetic/tree/usb';
    final engine = FakeDownloadEngine(), m = model(s, engine);
    await m.load();
    await add(m);
    final entry = m.entries.single;
    expect(entry.canPause, isFalse);
    expect(engine.jobs[entry.id]!.directoryUri.toString(), s.movies);
    await m.pause(entry.id);
    expect(engine.calls.where((c) => c.startsWith('pause ')), isEmpty);
    final uri = 'content://synthetic/tree/usb/document/${entry.id}';
    s.files[uri] = 128;
    engine.emit(
      EngineUpdate(
        entry.id,
        state: EngineState.done,
        bytes: 128,
        total: 128,
        savedUri: uri,
      ),
    );
    expect(entry.path, uri);
    m.dispose();
    final reopened = model(s, engine);
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.entries.single.missing, isFalse);
    s.denied = true;
    await reopened.remove(entry.id);
    expect(reopened.entries, hasLength(1));
    s.denied = false;
    await reopened.remove(entry.id);
    expect(reopened.entries, isEmpty);
    expect(s.files, isEmpty);
  });
  test('capacity and FAT32 limits reject an unsafe known size', () {
    expect(
      () => DownloadStorage.checkCapacity(
        const StorageStatus(
          name: 'USB',
          freeBytes: 1 << 40,
          maxFileBytes: 4294967295,
        ),
        5 << 30,
      ),
      throwsA(isA<StorageFailure>()),
    );
    expect(
      () => DownloadStorage.checkCapacity(
        const StorageStatus(name: 'USB', freeBytes: 1024),
        4096,
      ),
      throwsA(isA<StorageFailure>()),
    );
    expect(
      () => DownloadStorage.checkCapacity(
        const StorageStatus(name: 'unknown provider'),
        5 << 30,
      ),
      returnsNormally,
    );
  });
  test('disconnected completed download retains its entry until storage returns', () async {
    final s = storage();
    final folder = Directory('${temp.path}/removable')..createSync();
    await s.choose(false, folder.path);
    final engine = FakeDownloadEngine(), m = model(s, engine);
    addTearDown(m.dispose);
    await m.load();
    await add(m);
    final id = engine.lastId;
    engine.complete(id);
    final detached = '${temp.path}/detached';
    await folder.rename(detached);
    await m.refreshFiles();
    expect(m.entries.single.missing, isTrue);
    await m.remove(id);
    expect(m.entries, hasLength(1));
    expect(m.storageError, contains('Reconnect'));
    await Directory(detached).rename(folder.path);
    await m.refreshFiles();
    expect(m.entries.single.missing, isFalse);
    await m.remove(id);
    expect(m.entries, isEmpty);
  });
  test('unknown total still enforces a known filesystem file limit', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DownloadStorage.channel, (call) async => {
          'freeBytes': 1 << 40,
          'maxFileBytes': 100,
        });
    final s = storage();
    final engine = FakeDownloadEngine(), m = model(s, engine);
    addTearDown(m.dispose);
    await m.load();
    await add(m);
    engine.progress(engine.lastId, 101, -1);
    expect(m.entries.single.status.name, 'failed');
    expect(m.entries.single.error, 'storage');
    expect(m.storageError, contains('file-size limit'));
  });

  test('SAF retry preserves original job and progress while permission is denied', () async {
    final s = SafStorage(
      File('${temp.path}/dest.json'),
      '${temp.path}/internal',
    )..movies = 'content://synthetic/tree/usb';
    final engine = FakeDownloadEngine(), m = model(s, engine);
    addTearDown(m.dispose);
    await m.load();
    await add(m);
    final entry = m.entries.single;
    engine.progress(entry.id, 64, 128);
    engine.fail(entry.id);
    s.denied = true;
    final before = List<String>.of(engine.calls);
    await m.resume(entry.id);
    expect(engine.calls, before);
    expect(entry.bytes, 64);
    expect(entry.status.name, 'failed');
    expect(m.storageError, contains('Permission revoked'));
    s.denied = false;
    s.movies = 'content://synthetic/tree/new-folder';
    await m.resume(entry.id);
    expect(engine.jobs[entry.id]!.directoryUri.toString(),
        'content://synthetic/tree/usb');
    expect(entry.status.name, 'queued');
    expect(m.storageError, isNull);
  });

  test('paused filesystem download retains progress when drive is detached', () async {
    final s = storage();
    final folder = Directory('${temp.path}/paused-drive')..createSync();
    await s.choose(false, folder.path);
    final engine = FakeDownloadEngine(), m = model(s, engine);
    addTearDown(m.dispose);
    await m.load();
    await add(m);
    final entry = m.entries.single;
    engine.progress(entry.id, 64, 128);
    await m.pause(entry.id);
    final detached = await folder.rename('${temp.path}/detached-paused');
    final before = List<String>.of(engine.calls);
    await m.resume(entry.id);
    expect(engine.calls, before);
    expect(entry.status.name, 'paused');
    expect(entry.bytes, 64);
    await detached.rename(folder.path);
    await m.resume(entry.id);
    expect(engine.calls, contains('resume ${entry.id}'));
    expect(entry.bytes, 64);
    expect(m.storageError, isNull);
  });

  test('re-adding missing media cannot discard a disconnected download record', () async {
    final s = storage();
    final folder = Directory('${temp.path}/original-drive')..createSync();
    await s.choose(false, folder.path);
    final engine = FakeDownloadEngine(), m = model(s, engine);
    addTearDown(m.dispose);
    await m.load();
    await add(m);
    final entry = m.entries.single;
    engine.complete(entry.id);
    final detached = await folder.rename('${temp.path}/detached-original');
    await m.refreshFiles();
    await s.choose(false, null);
    expect(await m.add(accountId: 1, type: ItemType.movie, streamId: '1',
        title: 'Synthetic title', ext: 'mp4'), AddResult.refused);
    expect(m.entries.single.id, entry.id);
    expect(engine.jobs, hasLength(1));
    await detached.rename(folder.path);
    await m.refreshFiles();
    expect(m.entries.single.missing, isFalse);
  });
}
