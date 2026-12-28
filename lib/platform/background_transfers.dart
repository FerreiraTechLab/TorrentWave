import 'package:flutter/services.dart';

import '../state/torrent_controller.dart';
import '../ui/format.dart';

typedef TransferStatus = ({
  String title,
  String text,
  int progress,
  bool waiting,
});

/// Mantém o serviço de download do Android ligado enquanto houver o que baixar.
class BackgroundTransfers {
  BackgroundTransfers(this._controller) {
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'pauseAll':
          _controller.pauseAll();
        case 'saveProgress':
          _controller.saveProgress();
        case 'wifiChanged':
          _controller.setOnWifi(call.arguments as bool);
      }
    });
    _controller.addListener(_sync);
    _sync();
  }

  static const channel = MethodChannel('torrentwave/background');

  /// Informa se está no Wi-Fi e passa a avisar cada mudança por 'wifiChanged'.
  static Future<bool> watchWifi() async =>
      await channel.invokeMethod<bool>('watchWifi') ?? false;

  final TorrentController _controller;
  TransferStatus? _sent;

  Future<void> _sync() async {
    final status = transferStatus(
      _controller.items,
      waitingForWifi: _controller.waitingForWifi,
    );
    if (status == _sent) return;
    _sent = status;
    if (status == null) {
      await channel.invokeMethod<void>('stop');
      return;
    }
    final accepted = await channel.invokeMethod<bool>('update', {
      'title': status.title,
      'text': status.text,
      'progress': status.progress,
      'waiting': status.waiting,
    });
    // Recusado: esquece o envio para tentar de novo no próximo ciclo.
    if (accepted != true && _sent == status) _sent = null;
  }
}

/// Resumo para a notificação, ou `null` se não há nada baixando.
///
/// O progresso vai de 0 a 100; -1 significa que ainda não é conhecido.
TransferStatus? transferStatus(
  List<TorrentItem> items, {
  required bool waitingForWifi,
}) {
  final active = items.where((i) => i.isDownloading).toList();
  if (active.isEmpty) return null;
  var done = 0, wanted = 0, rate = 0;
  for (final item in active) {
    done += item.snapshot.done;
    wanted += item.snapshot.wanted;
    rate += item.snapshot.downloadRate;
  }
  return (
    title: active.length == 1
        ? active.single.name
        : 'Baixando ${active.length} torrents',
    text: waitingForWifi
        ? 'Aguardando Wi-Fi'
        : wanted == 0
        ? 'Buscando metadados'
        : '${formatPercent(done / wanted)}  ·  ↓ ${formatRate(rate)}',
    progress: wanted > 0
        ? done * 100 ~/ wanted
        : waitingForWifi
        ? 0
        : -1,
    waiting: waitingForWifi,
  );
}
