import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

class TorrentRecord {
  TorrentRecord({
    required this.infoHash,
    required this.name,
    required this.savePath,
    this.magnet,
    this.paused = false,
  });

  factory TorrentRecord.fromJson(Map<String, dynamic> json) => TorrentRecord(
    infoHash: json['infoHash'] as String,
    name: json['name'] as String,
    savePath: json['savePath'] as String,
    magnet: json['magnet'] as String?,
    paused: json['paused'] as bool? ?? false,
  );

  final String infoHash;
  String name;
  final String savePath;
  final String? magnet;
  bool paused;

  Map<String, dynamic> toJson() => {
    'infoHash': infoHash,
    'name': name,
    'savePath': savePath,
    'magnet': ?magnet,
    'paused': paused,
  };
}

class SavedState {
  SavedState({
    this.savePath,
    this.downloadLimit = 0,
    this.uploadLimit = 0,
    this.wifiOnly = true,
    List<TorrentRecord>? torrents,
  }) : torrents = torrents ?? [];

  /// Pasta escolhida pelo usuário; `null` usa a pasta padrão.
  String? savePath;
  int downloadLimit;
  int uploadLimit;

  /// Só tem efeito onde o app sabe distinguir Wi-Fi de dados móveis.
  bool wifiOnly;
  final List<TorrentRecord> torrents;
}

/// Guarda a lista de torrents e os dados de retomada na pasta do app.
///
/// As escritas são síncronas e atômicas para continuarem íntegras mesmo que o
/// app seja encerrado logo em seguida.
class SessionStore {
  SessionStore(this.root) {
    Directory(p.join(root.path, 'torrents')).createSync(recursive: true);
  }

  final Directory root;

  File get _stateFile => File(p.join(root.path, 'state.json'));
  File torrentFile(String hash) =>
      File(p.join(root.path, 'torrents', '$hash.torrent'));
  File _resumeFile(String hash) =>
      File(p.join(root.path, 'torrents', '$hash.resume'));

  SavedState load() {
    if (!_stateFile.existsSync()) return SavedState();
    try {
      final json =
          jsonDecode(_stateFile.readAsStringSync()) as Map<String, dynamic>;
      return SavedState(
        savePath: json['savePath'] as String?,
        downloadLimit: json['downloadLimit'] as int? ?? 0,
        uploadLimit: json['uploadLimit'] as int? ?? 0,
        wifiOnly: json['wifiOnly'] as bool? ?? true,
        torrents: [
          for (final t in json['torrents'] as List? ?? const [])
            TorrentRecord.fromJson(t as Map<String, dynamic>),
        ],
      );
    } on Object {
      // Preserva o arquivo ilegível em vez de sobrescrevê-lo no próximo save.
      _stateFile.renameSync('${_stateFile.path}.corrompido');
      return SavedState();
    }
  }

  void save(SavedState state) => _write(
    _stateFile,
    utf8.encode(
      jsonEncode({
        'savePath': state.savePath,
        'downloadLimit': state.downloadLimit,
        'uploadLimit': state.uploadLimit,
        'wifiOnly': state.wifiOnly,
        'torrents': [for (final t in state.torrents) t.toJson()],
      }),
    ),
  );

  /// Grava um `.torrent` ainda não validado, para o motor poder inspecioná-lo.
  File writeIncoming(Uint8List bytes) {
    final file = File(p.join(root.path, 'incoming.torrent'));
    file.writeAsBytesSync(bytes, flush: true);
    return file;
  }

  void saveTorrent(String hash, Uint8List bytes) =>
      _write(torrentFile(hash), bytes);

  void saveResume(String hash, Uint8List bytes) =>
      _write(_resumeFile(hash), bytes);

  Uint8List? loadResume(String hash) {
    final file = _resumeFile(hash);
    return file.existsSync() ? file.readAsBytesSync() : null;
  }

  void deleteTorrent(String hash) {
    for (final file in [torrentFile(hash), _resumeFile(hash)]) {
      if (file.existsSync()) file.deleteSync();
    }
  }

  void _write(File target, List<int> bytes) {
    final temp = File('${target.path}.tmp')
      ..writeAsBytesSync(bytes, flush: true);
    temp.renameSync(target.path);
  }
}
