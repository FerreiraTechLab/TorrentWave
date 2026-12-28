import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:torrentwave/platform/download_folder.dart';
import 'package:torrentwave/ui/format.dart';

void main() {
  test('usa a primeira pasta que permite gravar', () {
    final dir = Directory.systemTemp.createTempSync('tw_folder');
    addTearDown(() => dir.deleteSync(recursive: true));
    // Um arquivo no lugar da pasta falha até para o root.
    final blocked = File('${dir.path}/arquivo')..createSync();
    expect(
      firstUsableFolder([blocked.path, dir.path]),
      p.join(dir.path, 'TorrentWave'),
    );
    expect(Directory('${dir.path}/TorrentWave').existsSync(), isTrue);
    expect(
      () => firstUsableFolder([blocked.path]),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('explica os erros de disco e mantém os outros', () {
    expect(errorLabel('Permission denied'), contains('pause e retome'));
    expect(errorLabel('No space left on device'), contains('espaço'));
    expect(errorLabel('outro erro'), 'outro erro');
  });

  test('mostra a pasta do Android sem a raiz do armazenamento', () {
    expect(
      formatFolder('/storage/emulated/0/Download/TorrentWave'),
      'Download/TorrentWave',
    );
    expect(formatFolder('/home/ana/Downloads'), '/home/ana/Downloads');
  });
}
