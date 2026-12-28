import 'dart:typed_data';

import 'package:libtorrent_dart/libtorrent_dart.dart' as lt;

import 'torrent_engine.dart';

/// Motor baseado no libtorrent. Deve ser usado a partir de um único isolate:
/// a ponte nativa não é segura para chamadas concorrentes.
class LibtorrentEngine implements TorrentEngine {
  LibtorrentEngine() : _session = lt.createSession();

  /// `save_info_dict`: inclui os metadados, para reabrir magnets sem a rede.
  static const _saveInfoDict = 1 << 1;
  static const _normalPriority = 4;

  final lt.Session _session;
  final _handles = <int, lt.TorrentHandle>{};
  bool _networkEnabled = true;

  /// Próxima busca no DHT de cada torrent sem peers, e a espera até a seguinte.
  final _searches = <int, (DateTime, Duration)>{};
  static const _firstSearch = Duration(seconds: 2);
  static const _longestWait = Duration(minutes: 5);

  @override
  TorrentMeta inspectMagnet(String uri) => _guard(() {
    final info = lt.parseMagnetUri(uri);
    return _meta(info.infohashHex, info.name);
  });

  @override
  TorrentMeta inspectFile(String torrentPath) => _guard(() {
    final info = lt.loadTorrentFile(torrentPath);
    return _meta(info.infohashHex, info.name);
  });

  TorrentMeta _meta(String hash, String name) {
    // A ponte só expõe o hash v1; torrents exclusivamente v2 vêm zerados.
    if (hash.isEmpty || RegExp(r'^0+$').hasMatch(hash)) {
      throw const EngineException(
        'Torrents exclusivamente BitTorrent v2 ainda não são suportados.',
      );
    }
    return TorrentMeta(infoHash: hash.toLowerCase(), name: name);
  }

  @override
  int add({
    String? torrentPath,
    String? magnet,
    Uint8List? resumeData,
    required String savePath,
    required bool paused,
  }) => _guard(() {
    final lt.TorrentHandle handle;
    if (torrentPath != null) {
      handle = _session.addTorrentFromTags([
        lt.LibtorrentTagItem.stringValue(
          lt.LibtorrentTag.torFilename,
          torrentPath,
        ),
        if (resumeData != null && resumeData.isNotEmpty) ...[
          lt.LibtorrentTagItem.bytesValue(
            lt.LibtorrentTag.torResumeData,
            resumeData,
          ),
          lt.LibtorrentTagItem.intValue(
            lt.LibtorrentTag.torResumeDataSize,
            resumeData.length,
          ),
        ],
        lt.LibtorrentTagItem.stringValue(
          lt.LibtorrentTag.torSavePath,
          savePath,
        ),
      ]);
    } else if (magnet != null) {
      handle = _session.addMagnet(magnetUri: magnet, savePath: savePath);
    } else {
      throw ArgumentError('Informe torrentPath ou magnet.');
    }
    _handles[handle.id] = handle;
    // Sem isso, a fila automática do libtorrent desfaria a pausa do usuário.
    handle.unsetFlags(lt.LibtorrentTorrentFlags.autoManaged);
    paused ? handle.pause() : handle.resume();
    return handle.id;
  });

  @override
  TorrentSnapshot snapshot(int id) => _guard(() {
    final handle = _handle(id);
    final s = handle.getStatus();
    final stopped = s.paused || !_networkEnabled;
    if (stopped || s.numPeers > 0 || s.progress >= 1) {
      _searches.remove(id);
    } else {
      _searchPeers(handle);
    }
    return TorrentSnapshot(
      phase: switch (s.state) {
        lt.LibtorrentTorrentState.downloadingMetadata => TorrentPhase.metadata,
        lt.LibtorrentTorrentState.downloading => TorrentPhase.downloading,
        lt.LibtorrentTorrentState.finished ||
        lt.LibtorrentTorrentState.seeding => TorrentPhase.seeding,
        _ => TorrentPhase.checking,
      },
      paused: s.paused,
      progress: s.progress.clamp(0.0, 1.0),
      // A média do libtorrent demora a cair depois da pausa.
      downloadRate: stopped ? 0 : s.downloadPayloadRate.round(),
      uploadRate: stopped ? 0 : s.uploadPayloadRate.round(),
      done: s.totalWantedDone,
      wanted: s.totalWanted,
      peers: s.numPeers,
      seeds: s.numSeeds,
      error: s.error,
    );
  });

  /// O libtorrent pergunta ao DHT assim que o torrent abre. Se o DHT ainda não
  /// se conectou, a pergunta se perde e só volta minutos depois; até lá, um
  /// magnet sem tracker ficaria parado.
  void _searchPeers(lt.TorrentHandle handle) {
    final now = DateTime.now();
    final (due, wait) = _searches[handle.id] ??= (
      now.add(_firstSearch),
      _firstSearch,
    );
    if (now.isBefore(due)) return;
    handle.forceDhtAnnounce();
    final next = wait * 2 > _longestWait ? _longestWait : wait * 2;
    _searches[handle.id] = (now.add(next), next);
  }

  @override
  List<TorrentFile> files(int id) => _guard(() {
    final handle = _handle(id);
    if (handle.getStatus().state ==
        lt.LibtorrentTorrentState.downloadingMetadata) {
      return const [];
    }
    final entries = handle.getFiles();
    final done = handle.getFileProgress();
    final priorities = handle.getFilePriorities();
    return [
      for (final (i, f) in entries.indexed)
        if (f.flags & _padFile == 0)
          TorrentFile(
            index: f.index,
            path: f.path,
            size: f.size,
            done: i < done.length ? done[i] : 0,
            wanted: i >= priorities.length || priorities[i] > 0,
          ),
    ];
  });

  static const _padFile = 1;

  @override
  void setWantedFiles(int id, Set<int> indexes) => _guard(() {
    final handle = _handle(id);
    handle.prioritizeFiles([
      for (final f in handle.getFiles())
        indexes.contains(f.index) ? _normalPriority : 0,
    ]);
  });

  @override
  void pause(int id) => _guard(() => _handle(id).pause());

  @override
  void resume(int id) => _guard(() => _handle(id).resume());

  @override
  void remove(int id, {required bool deleteFiles}) => _guard(() {
    // O pacote apaga os arquivos por padrão: o valor precisa ser explícito.
    _handle(id).cancel(deleteFiles: deleteFiles);
    _handles.remove(id);
    _searches.remove(id);
  });

  @override
  Uint8List resumeData(int id) =>
      _guard(() => _handle(id).getResumeData(flags: _saveInfoDict));

  @override
  void setLimits({required int download, required int upload}) => _guard(() {
    _session.setDownloadRateLimit(download);
    _session.setUploadRateLimit(upload);
  });

  @override
  void setNetworkEnabled(bool enabled) => _guard(() {
    if (enabled == _networkEnabled) return;
    _networkEnabled = enabled;
    enabled ? _session.resume() : _session.pause();
    // A pausa da sessão não alcança a descoberta de peers, que segue na rede.
    _session
      ..setDhtEnabled(enabled)
      ..setLsdEnabled(enabled)
      ..setUpnpEnabled(enabled)
      ..setNatPmpEnabled(enabled);
  });

  @override
  void close() {
    _handles.clear();
    _session.close();
  }

  lt.TorrentHandle _handle(int id) =>
      _handles[id] ?? (throw const EngineException('Torrent não encontrado.'));

  T _guard<T>(T Function() body) {
    try {
      return body();
    } on lt.LibtorrentException catch (e) {
      throw EngineException(e.message);
    }
  }
}
