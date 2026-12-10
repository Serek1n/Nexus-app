import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/services/settings_sync.dart';

void main() {
  test('шифрование: туда-обратно, чужой пароль и порча не проходят', () async {
    final a = SyncCrypto('correct horse battery');
    final blob = await a.seal({'v': 1, 'favorites': ['x'], 'secret': 'uuid-1234'});
    expect(blob.startsWith(SyncCrypto.prefix), isTrue);
    expect(blob.contains('uuid-1234'), isFalse);
    // Другое устройство с тем же паролем.
    final b = SyncCrypto('correct horse battery');
    expect((await b.open(blob))!['favorites'], ['x']);
    expect(await SyncCrypto('wrong password').open(blob), isNull);
    final i = blob.length - 5;
    final bad = blob.substring(0, i) + (blob[i] == 'A' ? 'B' : 'A') + blob.substring(i + 1);
    expect(await b.open(bad), isNull);
    expect(await b.open('nexus-backup:3:abc'), isNull);
    expect(await b.open('${SyncCrypto.prefix}!!!'), isNull);
  });

  test('повторное шифрование даёт разный шифротекст', () async {
    final a = SyncCrypto('pass12345');
    expect(await a.seal({'a': 1}) != await a.seal({'a': 1}), isTrue);
  });

  test('объединение: подписки и избранное складываются, остальное — от свежей стороны', () {
    final local = {
      't': 100,
      'subs': [
        {'url': 'https://a', 'title': 'A'}
      ],
      'favorites': ['s1'],
      'rules': ['local'],
    };
    final remote = {
      't': 200,
      'subs': [
        {'url': 'https://b', 'title': 'B'},
        {'url': 'https://a', 'title': 'A2'}
      ],
      'favorites': ['s2', 's1'],
      'rules': ['remote'],
    };
    final m = mergeSync(local, remote);
    expect(m['t'], 200);
    expect(m['rules'], ['remote']);
    expect((m['subs'] as List).map((e) => e['url']), ['https://a', 'https://b']);
    expect(m['favorites'], ['s1', 's2']);
    final m2 = mergeSync({...local, 't': 300}, remote);
    expect(m2['rules'], ['local']);
    expect(m2['t'], 300);
  });
}
