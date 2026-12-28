import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:torrentwave/engine/torrent_engine.dart';

/// Motor em memória. O conteúdo de um `.torrent` falso é "hash|nome".
class FakeEngine implements TorrentEngine {
  final snapshots = <int, TorrentSnapshot>{};
  final added = <Map<String, Object?>>[];
  final wanted = <int, Set<int>>{};
  final removed = <(int, bool)>[];
  (int, int)? limits;
  Uint8List resumeBytes = Uint8List.fromList(utf8.encode('d1:ai1ee'));
  bool closed = false;

  /// Cada ligar/desligar da rede, com quantos torrents já estavam abertos.
  final network = <(bool, int)>[];

  @override
  TorrentMeta inspectMagnet(String uri) => TorrentMeta(
    infoHash: RegExp('btih:([^&]+)').firstMatch(uri)![1]!,
    name: '',
  );

  @override
  TorrentMeta inspectFile(String torrentPath) {
    final text = File(torrentPath).readAsStringSync();
    if (text.isEmpty) throw const EngineException('arquivo vazio');
    final parts = text.split('|');
    if (parts.length < 2) return const TorrentMeta(infoHash: 'x', name: 'Meta');
    return TorrentMeta(infoHash: parts[0], name: parts[1]);
  }

  @override
  int add({
    String? torrentPath,
    String? magnet,
    Uint8List? resumeData,
    required String savePath,
    required bool paused,
  }) {
    added.add({
      'torrent': torrentPath,
      'magnet': magnet,
      'resume': resumeData,
      'paused': paused,
    });
    final id = added.length;
    snapshots[id] = TorrentSnapshot(
      phase: torrentPath == null
          ? TorrentPhase.metadata
          : TorrentPhase.downloading,
      paused: paused,
      progress: 0.5,
      done: 512 * 1024,
      wanted: 1024 * 1024,
      downloadRate: 128 * 1024,
      peers: 7,
    );
    return id;
  }

  @override
  TorrentSnapshot snapshot(int id) => snapshots[id]!;

  @override
  List<TorrentFile> files(int id) => [
    for (var i = 0; i < 2; i++)
      TorrentFile(
        index: i,
        path: 'arquivo$i.iso',
        size: 1024,
        done: 512,
        wanted: wanted[id]?.contains(i) ?? true,
      ),
  ];

  @override
  void setWantedFiles(int id, Set<int> indexes) => wanted[id] = indexes;

  @override
  void pause(int id) {}

  @override
  void resume(int id) {}

  @override
  void remove(int id, {required bool deleteFiles}) =>
      removed.add((id, deleteFiles));

  @override
  Uint8List resumeData(int id) => resumeBytes;

  @override
  void setLimits({required int download, required int upload}) =>
      limits = (download, upload);

  @override
  void setNetworkEnabled(bool enabled) => network.add((enabled, added.length));

  @override
  void close() => closed = true;
}
