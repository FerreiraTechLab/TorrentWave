import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../data/bencode.dart';
import '../data/session_store.dart';
import '../engine/torrent_engine.dart';

class TorrentItem {
  TorrentItem(this.record);

  final TorrentRecord record;

  /// `null` se o motor não conseguiu abrir este torrent.
  int? engineId;
  TorrentSnapshot snapshot = const TorrentSnapshot(
    phase: TorrentPhase.checking,
    paused: true,
  );
  String? failure;

  bool _hasMetadata = false;
  (int, bool)? _savedAt;

  String get hash => record.infoHash;
  String get name => record.name;
  String get error => failure ?? snapshot.error;
  bool get paused => record.paused;

  /// Ainda tem algo a baixar e pode avançar sozinho.
  bool get isDownloading => !paused && error.isEmpty && !snapshot.isComplete;
}

class TorrentController extends ChangeNotifier {
  TorrentController({
    required this.engine,
    required this.store,
    required this.defaultSavePath,
    this._onWifi,
  }) {
    _state = store.load();
    // Antes de abrir os torrents, para nada escapar pelos dados móveis.
    engine.setNetworkEnabled(!waitingForWifi);
    engine.setLimits(
      download: _state.downloadLimit,
      upload: _state.uploadLimit,
    );
    for (final record in _state.torrents) {
      final item = TorrentItem(record);
      _open(item);
      _items.add(item);
    }
    refresh();
  }

  static const _saveEveryTicks = 30;

  final TorrentEngine engine;
  final SessionStore store;
  final String defaultSavePath;

  /// Chamado com os arquivos de um torrent que acabou de ficar completo.
  void Function(List<String> paths)? onFinished;

  /// `null` em plataformas que não distinguem Wi-Fi de dados móveis.
  bool? _onWifi;

  late final SavedState _state;
  final _items = <TorrentItem>[];
  Timer? _timer;
  int _ticks = 0;
  bool _closed = false;

  List<TorrentItem> get items => List.unmodifiable(_items);
  String get savePath => _state.savePath ?? defaultSavePath;
  int get downloadLimit => _state.downloadLimit;
  int get uploadLimit => _state.uploadLimit;
  bool get canChooseWifiOnly => _onWifi != null;
  bool get wifiOnly => _state.wifiOnly;
  bool get waitingForWifi => _state.wifiOnly && _onWifi == false;
  int get totalDownloadRate =>
      _items.fold(0, (sum, i) => sum + i.snapshot.downloadRate);
  int get totalUploadRate =>
      _items.fold(0, (sum, i) => sum + i.snapshot.uploadRate);

  TorrentItem? find(String? hash) =>
      _items.where((i) => i.hash == hash).firstOrNull;

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      refresh();
      if (++_ticks % _saveEveryTicks == 0) saveProgress();
    });
  }

  TorrentItem addMagnet(String uri) {
    final magnet = uri.trim();
    final meta = engine.inspectMagnet(magnet);
    return _add(meta, magnet: magnet);
  }

  /// Nome do torrent em [bytes]; falha se o arquivo não for válido.
  String torrentName(Uint8List bytes) =>
      _withIncoming(bytes, (path) => engine.inspectFile(path).name);

  T _withIncoming<T>(Uint8List bytes, T Function(String path) use) {
    final incoming = store.writeIncoming(bytes);
    try {
      return use(incoming.path);
    } finally {
      incoming.deleteSync();
    }
  }

  TorrentItem addTorrentBytes(Uint8List bytes) => _withIncoming(bytes, (path) {
    final meta = engine.inspectFile(path);
    _rejectDuplicate(meta);
    store.saveTorrent(meta.infoHash, bytes);
    return _add(meta);
  });

  void _rejectDuplicate(TorrentMeta meta) {
    if (find(meta.infoHash) != null) {
      throw const EngineException('Este torrent já está na lista.');
    }
  }

  TorrentItem _add(TorrentMeta meta, {String? magnet}) {
    _rejectDuplicate(meta);
    final item = TorrentItem(
      TorrentRecord(
        infoHash: meta.infoHash,
        name: meta.name.isEmpty ? meta.infoHash : meta.name,
        savePath: savePath,
        magnet: magnet,
      ),
    );
    _open(item);
    if (item.failure case final message?) {
      store.deleteTorrent(item.hash);
      throw EngineException(message);
    }
    _items.add(item);
    _state.torrents.add(item.record);
    store.save(_state);
    refresh();
    return item;
  }

  void _open(TorrentItem item) {
    final record = item.record;
    final file = store.torrentFile(record.infoHash);
    item._hasMetadata = file.existsSync();
    try {
      item.engineId = engine.add(
        torrentPath: item._hasMetadata ? file.path : null,
        magnet: item._hasMetadata ? null : record.magnet,
        resumeData: item._hasMetadata
            ? store.loadResume(record.infoHash)
            : null,
        savePath: record.savePath,
        paused: record.paused,
      );
    } on Object catch (e) {
      item.failure = '$e';
    }
  }

  void setPaused(TorrentItem item, bool paused) {
    final id = item.engineId;
    if (id == null) return;
    paused ? engine.pause(id) : engine.resume(id);
    item.record.paused = paused;
    store.save(_state);
    refresh();
  }

  void pauseAll() {
    for (final item in _items) {
      if (!item.paused) setPaused(item, true);
    }
  }

  void remove(TorrentItem item, {required bool deleteFiles}) {
    if (item.engineId case final id?) {
      engine.remove(id, deleteFiles: deleteFiles);
    }
    _items.remove(item);
    _state.torrents.remove(item.record);
    store.save(_state);
    store.deleteTorrent(item.hash);
    notifyListeners();
  }

  List<TorrentFile> filesOf(TorrentItem item) {
    final id = item.engineId;
    return id == null ? const [] : engine.files(id);
  }

  void setWantedFiles(TorrentItem item, Set<int> indexes) {
    final id = item.engineId;
    if (id == null) return;
    engine.setWantedFiles(id, indexes);
    item._savedAt = null;
    refresh();
  }

  /// Vale só para os próximos torrents; os atuais continuam onde estão.
  void setSavePath(String path) {
    _state.savePath = path;
    store.save(_state);
    notifyListeners();
  }

  void setLimits({required int download, required int upload}) {
    engine.setLimits(download: download, upload: upload);
    _state
      ..downloadLimit = download
      ..uploadLimit = upload;
    store.save(_state);
    notifyListeners();
  }

  void setWifiOnly(bool value) {
    _state.wifiOnly = value;
    store.save(_state);
    _applyNetwork();
  }

  void setOnWifi(bool value) {
    _onWifi = value;
    _applyNetwork();
  }

  void _applyNetwork() {
    if (_closed) return;
    engine.setNetworkEnabled(!waitingForWifi);
    refresh();
  }

  void refresh() {
    if (_closed) return;
    final finished = <TorrentItem>[];
    for (final item in _items) {
      final id = item.engineId;
      if (id == null) continue;
      try {
        final wasDownloading = item.isDownloading;
        item.snapshot = engine.snapshot(id);
        if (wasDownloading && item.snapshot.isComplete) finished.add(item);
        if (!item._hasMetadata &&
            item.snapshot.phase != TorrentPhase.metadata) {
          _storeMetadata(item, id);
        }
      } on EngineException catch (e) {
        item.failure = e.message;
        item.engineId = null;
      }
    }
    // Ao terminar, o serviço do Android desliga e o processo pode morrer: não
    // dá para esperar o próximo salvamento periódico.
    if (finished.isNotEmpty) saveProgress();
    if (onFinished case final notify?) {
      for (final item in finished) {
        notify([
          for (final f in filesOf(item))
            if (f.wanted) p.join(item.record.savePath, f.path),
        ]);
      }
    }
    notifyListeners();
  }

  void _storeMetadata(TorrentItem item, int id) {
    final torrent = torrentFromResumeData(engine.resumeData(id));
    if (torrent == null) return;
    store.saveTorrent(item.hash, torrent);
    item._hasMetadata = true;
    item.record.name = engine
        .inspectFile(store.torrentFile(item.hash).path)
        .name;
    store.save(_state);
  }

  /// Grava os dados de retomada dos torrents que mudaram desde a última vez.
  void saveProgress() {
    if (_closed) return;
    for (final item in _items) {
      final id = item.engineId;
      final mark = (item.snapshot.done, item.paused);
      if (id == null || !item._hasMetadata || item._savedAt == mark) continue;
      try {
        store.saveResume(item.hash, engine.resumeData(id));
        item._savedAt = mark;
      } on EngineException {
        // Tenta de novo no próximo ciclo.
      }
    }
  }

  void close() {
    if (_closed) return;
    _timer?.cancel();
    refresh();
    saveProgress();
    _closed = true;
    engine.close();
  }

  @override
  void dispose() {
    close();
    super.dispose();
  }
}
