import '../engine/torrent_engine.dart';
import '../state/torrent_controller.dart';

String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = unit == 0 || value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(digits).replaceAll('.', ',')} ${units[unit]}';
}

String formatRate(int bytesPerSecond) => '${formatBytes(bytesPerSecond)}/s';

String formatPercent(double progress) {
  // Arredonda para baixo: 99,96% não pode aparecer como concluído.
  final value = (progress * 1000).floor() / 10;
  return '${value.toStringAsFixed(1).replaceAll('.', ',')}%';
}

String formatEta(Duration eta) {
  if (eta.inDays > 0) return '${eta.inDays} d ${eta.inHours % 24} h';
  if (eta.inHours > 0) return '${eta.inHours} h ${eta.inMinutes % 60} min';
  if (eta.inMinutes > 0) return '${eta.inMinutes} min';
  return '${eta.inSeconds} s';
}

String statusLabel(TorrentItem item, {required bool waitingForWifi}) {
  if (item.error.isNotEmpty) return 'Erro';
  if (item.paused) return item.snapshot.isComplete ? 'Concluído' : 'Pausado';
  if (waitingForWifi) return 'Aguardando Wi-Fi';
  return switch (item.snapshot.phase) {
    TorrentPhase.checking => 'Verificando',
    TorrentPhase.metadata => 'Buscando metadados',
    TorrentPhase.downloading => 'Baixando',
    TorrentPhase.seeding => 'Semeando',
  };
}

/// Tira do caminho a raiz do armazenamento do Android, que não ajuda ninguém a
/// achar a pasta.
String formatFolder(String path) =>
    path.replaceFirst(RegExp(r'^/storage/emulated/\d+/'), '');

/// Troca os erros de disco mais comuns por uma instrução; os demais passam
/// como vieram do motor.
String errorLabel(String error) {
  final text = error.toLowerCase();
  if (text.contains('permission denied')) {
    // Típico do Android após reinstalar: os arquivos antigos não são mais dele.
    return 'Sem permissão para gravar. Se já houver arquivos deste torrent na '
        'pasta, mova-os ou apague-os; depois pause e retome.';
  }
  if (text.contains('no space left')) {
    return 'Falta espaço no aparelho. Libere espaço, depois pause e retome.';
  }
  return error;
}
