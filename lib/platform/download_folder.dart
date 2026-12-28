import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const _channel = MethodChannel('torrentwave/downloads');

/// Pasta padrão dos downloads, já criada.
Future<String> defaultDownloadFolder() async {
  final public = Platform.isAndroid
      ? await _channel.invokeMethod<String>('directory')
      : (await getDownloadsDirectory())?.path;
  final own = Platform.isAndroid ? await getExternalStorageDirectory() : null;
  final fallback = own ?? await getApplicationDocumentsDirectory();
  return firstUsableFolder([?public, fallback.path]);
}

/// Avisa o Android dos arquivos prontos: sem isso, os gravados pelo libtorrent
/// não aparecem na galeria nem nos players.
Future<void> indexDownloads(List<String> paths) =>
    _channel.invokeMethod<void>('index', paths);

/// Cria `TorrentWave` na primeira das pastas [bases] que permitir gravar.
String firstUsableFolder(List<String> bases) {
  late FileSystemException failure;
  for (final base in bases) {
    final dir = Directory(p.join(base, 'TorrentWave'));
    try {
      dir.createSync(recursive: true);
      return dir.path;
    } on FileSystemException catch (e) {
      failure = e;
    }
  }
  throw failure;
}
