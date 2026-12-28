import 'package:flutter/services.dart';

/// Links magnet que outros apps, como o navegador, abrem no TorrentWave.
abstract final class IncomingLinks {
  static const channel = MethodChannel('torrentwave/links');

  /// Entrega o link que abriu o app, se houver, e os que chegarem depois.
  static Future<void> listen(void Function(String link) onLink) {
    Future<void> take() async {
      final link = await channel.invokeMethod<String>('takeLink');
      if (link != null) onLink(link);
    }

    channel.setMethodCallHandler((call) async {
      if (call.method == 'linkAvailable') await take();
    });
    return take();
  }
}
