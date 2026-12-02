import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/core/models.dart';
import 'harness.dart';

void main() {
  Future<Harness> seeded(Map<String, Object> prefs) async {
    final h = await Harness.createPlain(prefs: prefs);
    h.db.write((d) {
      Account(name: 'First', kind: AccountKind.m3u, url: 'http://first.test/list.m3u').insert(d);
      Account(name: 'Second', kind: AccountKind.m3u, url: 'http://second.test/list.m3u').insert(d);
    });
    await h.model.loadAccounts();
    return h;
  }

  test('fixed startup selection does not override later manual switches', () async {
    final h = await seeded({'playlist': '1', 'playlist.startup': '2'});
    expect(h.model.account?.name, 'Second');
    h.model.selectPlaylist(h.model.accounts.first);
    await h.model.loadAccounts();
    expect(h.model.account?.name, 'First');
    expect(h.model.prefs.startupPlaylist, '2');
    await h.model.setStartupPlaylist(null);
    expect(h.model.prefs.startupPlaylist, isNull);
    h.model.dispose();
  });

  test('all startup mode and last-used fallback', () async {
    final h = await seeded({'playlist': '2', 'playlist.startup': 'all'});
    expect(h.model.allPlaylists, isTrue);
    h.model.dispose();
    final fallback = await seeded({'playlist': '2', 'playlist.startup': '99'});
    expect(fallback.model.account?.name, 'Second');
    expect(fallback.model.allPlaylists, isFalse);
    fallback.model.dispose();
  });

  test('existing users keep last-used playlist; invalid choices rejected', () async {
    final h = await seeded({'playlist': '2'});
    expect(h.model.account?.name, 'Second');
    await expectLater(h.model.setStartupPlaylist('99'), throwsArgumentError);
    await h.model.setStartupPlaylist('1');
    expect(h.model.account?.name, 'Second');
    expect(h.model.prefs.startupPlaylist, '1');
    h.model.dispose();
  });
}
