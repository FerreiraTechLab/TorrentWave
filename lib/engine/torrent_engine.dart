/// Contrato entre o app e o motor BitTorrent.
///
/// O restante do app só conhece este arquivo, para que o motor possa ser
/// trocado sem mexer nas telas nem no armazenamento.
library;

import 'dart:typed_data';

enum TorrentPhase { checking, metadata, downloading, seeding }

class TorrentMeta {
  const TorrentMeta({required this.infoHash, required this.name});

  final String infoHash;
  final String name;
}

class TorrentSnapshot {
  const TorrentSnapshot({
    required this.phase,
    required this.paused,
    this.progress = 0,
    this.downloadRate = 0,
    this.uploadRate = 0,
    this.done = 0,
    this.wanted = 0,
    this.peers = 0,
    this.seeds = 0,
    this.error = '',
  });

  final TorrentPhase phase;
  final bool paused;

  /// De 0 a 1.
  final double progress;

  /// Bytes por segundo.
  final int downloadRate;
  final int uploadRate;

  /// Bytes concluídos e totais, contando só os arquivos selecionados.
  final int done;
  final int wanted;
  final int peers;
  final int seeds;
  final String error;

  bool get isComplete => phase == TorrentPhase.seeding;

  /// Tempo restante, ou `null` quando não dá para estimar.
  Duration? get eta {
    if (paused || phase != TorrentPhase.downloading || downloadRate <= 0) {
      return null;
    }
    return Duration(seconds: ((wanted - done) / downloadRate).ceil());
  }
}

class TorrentFile {
  const TorrentFile({
    required this.index,
    required this.path,
    required this.size,
    required this.done,
    required this.wanted,
  });

  final int index;
  final String path;
  final int size;
  final int done;
  final bool wanted;
}

class EngineException implements Exception {
  const EngineException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class TorrentEngine {
  TorrentMeta inspectMagnet(String uri);

  TorrentMeta inspectFile(String torrentPath);

  /// Adiciona um torrent e devolve o identificador dele nesta sessão.
  ///
  /// Exige [torrentPath] ou [magnet]. [resumeData] evita reverificar o disco.
  int add({
    String? torrentPath,
    String? magnet,
    Uint8List? resumeData,
    required String savePath,
    required bool paused,
  });

  TorrentSnapshot snapshot(int id);

  /// Vazio enquanto os metadados de um magnet não chegarem.
  List<TorrentFile> files(int id);

  void setWantedFiles(int id, Set<int> indexes);

  void pause(int id);

  void resume(int id);

  void remove(int id, {required bool deleteFiles});

  Uint8List resumeData(int id);

  /// Limites globais em bytes por segundo; 0 significa sem limite.
  void setLimits({required int download, required int upload});

  /// Suspende ou retoma todo o tráfego, sem mexer na pausa de cada torrent.
  void setNetworkEnabled(bool enabled);

  void close();
}
