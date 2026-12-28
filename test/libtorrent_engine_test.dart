import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:libtorrent_dart/libtorrent_dart.dart' as lt;
import 'package:torrentwave/data/bencode.dart';
import 'package:torrentwave/engine/libtorrent_engine.dart';
import 'package:torrentwave/engine/torrent_engine.dart';

/// Usa o motor nativo de verdade, só com arquivos locais.
void main() {
  test('verifica, salva, reabre, escolhe arquivos e remove', () async {
    final dir = Directory.systemTemp.createTempSync('tw_native');
    addTearDown(() => dir.deleteSync(recursive: true));
    final content = Directory('${dir.path}/pacote')..createSync();
    for (final name in ['a.bin', 'b.bin']) {
      File('${content.path}/$name').writeAsBytesSync(Uint8List(100000));
    }
    final torrent = '${dir.path}/pacote.torrent';
    lt.createTorrentFile(sourcePath: content.path, outputPath: torrent);

    var engine = LibtorrentEngine();
    final meta = engine.inspectFile(torrent);
    expect(meta.name, 'pacote');

    Future<void> untilComplete(int id) async {
      for (var i = 0; i < 100 && !engine.snapshot(id).isComplete; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(engine.snapshot(id).isComplete, isTrue);
    }

    var id = engine.add(
      torrentPath: torrent,
      savePath: dir.path,
      paused: false,
    );
    await untilComplete(id);
    final resume = engine.resumeData(id);
    engine.close();

    // O .torrent refeito a partir da retomada precisa ser o mesmo torrent.
    final rebuilt = '${dir.path}/refeito.torrent';
    File(rebuilt).writeAsBytesSync(torrentFromResumeData(resume)!);
    engine = LibtorrentEngine();
    expect(engine.inspectFile(rebuilt).infoHash, meta.infoHash);

    id = engine.add(
      torrentPath: rebuilt,
      resumeData: resume,
      savePath: dir.path,
      paused: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(engine.snapshot(id).paused, isTrue);
    expect(engine.snapshot(id).progress, 1);

    engine.setWantedFiles(id, {0});
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(engine.files(id).map((f) => f.wanted), [true, false]);

    engine.remove(id, deleteFiles: false);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(File('${content.path}/a.bin').existsSync(), isTrue);
    expect(() => engine.snapshot(id), throwsA(isA<EngineException>()));
    expect(
      () => engine.inspectMagnet('magnet:?xt=invalido'),
      throwsA(isA<EngineException>()),
    );
    engine.close();
  });
}
