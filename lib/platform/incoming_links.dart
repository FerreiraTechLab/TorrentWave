import 'dart:io';

import 'package:flutter/services.dart';

/// Links magnet e arquivos `.torrent` que outros apps abrem no TorrentWave.
abstract final class IncomingLinks {
  static const channel = MethodChannel('torrentwave/links');

  /// Entrega o que abriu o app, se houver, e o que chegar depois.
  static Future<void> listen({
    required void Function(String link) onMagnet,
    required void Function(Uint8List bytes) onTorrentFile,
  }) {
    Future<void> take() async {
      switch (await channel.invokeMethod<Object>('takeLink')) {
        case final Uint8List bytes:
          onTorrentFile(bytes);
        case final String link when link.toLowerCase().startsWith('magnet:'):
          onMagnet(link);
        // No Linux e no Windows o arquivo chega pelo caminho.
        case final String path:
          onTorrentFile(await _read(path));
      }
    }

    channel.setMethodCallHandler((call) async {
      if (call.method == 'linkAvailable') await take();
    });
    return take();
  }

  /// Vazio se não der para ler: o diálogo mostra que o arquivo é inválido.
  static Future<Uint8List> _read(String path) async {
    try {
      return await File(path).readAsBytes();
    } on FileSystemException {
      return Uint8List(0);
    }
  }
}
