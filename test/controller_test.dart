import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:torrentwave/data/session_store.dart';
import 'package:torrentwave/engine/torrent_engine.dart';
import 'package:torrentwave/state/torrent_controller.dart';

import 'fake_engine.dart';

void main() {
  late Directory dir;
  late FakeEngine engine;

  TorrentController open({bool? onWifi}) {
    engine = FakeEngine();
    return TorrentController(
      engine: engine,
      store: SessionStore(dir),
      defaultSavePath: '/downloads',
      onWifi: onWifi,
    );
  }

  Uint8List torrent(String text) => Uint8List.fromList(utf8.encode(text));

  setUp(() => dir = Directory.systemTemp.createTempSync('tw_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('restaura torrents, pausa, limites e dados de retomada', () {
    final c = open();
    final item = c.addTorrentBytes(torrent('abc|Debian'));
    c.setPaused(item, true);
    c.setLimits(download: 2048, upload: 1024);
    c.close();
    expect(engine.closed, isTrue);

    final again = open();
    expect(again.items.single.name, 'Debian');
    expect(again.items.single.paused, isTrue);
    expect(engine.added.single['paused'], isTrue);
    expect(engine.added.single['resume'], isNotNull);
    expect(engine.limits, (2048, 1024));
  });

  test('guarda os metadados quando um magnet os recebe', () {
    final c = open();
    final item = c.addMagnet(' magnet:?xt=urn:btih:abc ');
    expect(item.name, 'abc');
    engine.resumeBytes = torrent('d4:infod4:name3:isoee');
    engine.snapshots[1] = const TorrentSnapshot(
      phase: TorrentPhase.downloading,
      paused: false,
    );
    c.refresh();
    expect(item.name, 'Meta');
    c.close();

    open();
    expect(engine.added.single['torrent'], isNotNull);
    expect(engine.added.single['magnet'], isNull);
  });

  test('magnet sem metadados volta pelo próprio link', () {
    open()
      ..addMagnet('magnet:?xt=urn:btih:abc')
      ..close();
    open();
    expect(engine.added.single['magnet'], 'magnet:?xt=urn:btih:abc');
  });

  test('ao terminar, salva a retomada e avisa os arquivos uma vez', () {
    final c = open()..addTorrentBytes(torrent('abc|Debian'));
    expect(c.store.loadResume('abc'), isNull);
    final finished = <List<String>>[];
    c.onFinished = finished.add;
    engine.wanted[1] = {1};
    engine.snapshots[1] = const TorrentSnapshot(
      phase: TorrentPhase.seeding,
      paused: false,
      progress: 1,
    );
    c
      ..refresh()
      ..refresh();
    expect(c.store.loadResume('abc'), isNotNull);
    expect(finished, [
      [p.join('/downloads', 'arquivo1.iso')],
    ]);
  });

  test('só no Wi-Fi: bloqueia antes de abrir e volta sozinho', () {
    open(onWifi: true)
      ..addTorrentBytes(torrent('abc|Debian'))
      ..close();
    final c = open(onWifi: false);
    expect(engine.network, [(false, 0)]);
    expect(c.waitingForWifi, isTrue);
    expect(c.items.single.paused, isFalse);
    c.setOnWifi(true);
    expect(engine.network.last.$1, isTrue);
    c.setOnWifi(false);
    expect(engine.network.last.$1, isFalse);
    c.setWifiOnly(false);
    expect(engine.network.last.$1, isTrue);
    c.close();
    expect(open(onWifi: false).waitingForWifi, isFalse);
  });

  test('sem distinção de rede, a opção não bloqueia nada', () {
    final c = open();
    expect(c.wifiOnly, isTrue);
    expect(c.canChooseWifiOnly, isFalse);
    expect(c.waitingForWifi, isFalse);
  });

  test('recusa duplicado sem perder o original', () {
    final c = open()..addTorrentBytes(torrent('abc|Debian'));
    expect(
      () => c.addTorrentBytes(torrent('abc|Outro')),
      throwsA(isA<EngineException>()),
    );
    expect(c.items, hasLength(1));
    expect(c.store.torrentFile('abc').readAsStringSync(), 'abc|Debian');
  });

  test('remover repassa a escolha de apagar arquivos e limpa o estado', () {
    final c = open();
    c.remove(c.addTorrentBytes(torrent('a|A')), deleteFiles: false);
    c.remove(c.addTorrentBytes(torrent('b|B')), deleteFiles: true);
    expect(engine.removed, [(1, false), (2, true)]);
    expect(c.store.torrentFile('a').existsSync(), isFalse);
    expect(open().items, isEmpty);
  });

  test('estado ilegível é preservado em outro arquivo', () {
    File('${dir.path}/state.json').writeAsStringSync('{quebrado');
    expect(open().items, isEmpty);
    expect(File('${dir.path}/state.json.corrompido').existsSync(), isTrue);
  });
}
