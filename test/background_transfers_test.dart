import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:torrentwave/data/session_store.dart';
import 'package:torrentwave/platform/background_transfers.dart';
import 'package:torrentwave/state/torrent_controller.dart';

import 'fake_engine.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Directory dir;
  late TorrentController controller;
  late List<MethodCall> calls;
  late bool accept;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tw_bg');
    controller = TorrentController(
      engine: FakeEngine(),
      store: SessionStore(dir),
      defaultSavePath: '/downloads',
    );
    calls = [];
    accept = true;
    messenger.setMockMethodCallHandler(BackgroundTransfers.channel, (c) async {
      calls.add(c);
      return c.method == 'update' ? accept : null;
    });
    BackgroundTransfers(controller);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  void add(String hash) => controller.addTorrentBytes(
    Uint8List.fromList(utf8.encode('$hash|Debian')),
  );

  test('liga ao baixar, não repete e desliga com "Pausar tudo"', () async {
    expect(calls, isEmpty);
    add('a');
    await pumpEventQueue();
    expect(calls.single.arguments, {
      'title': 'Debian',
      'text': '50,0%  ·  ↓ 128 KB/s',
      'progress': 50,
      'waiting': false,
    });
    controller.refresh();
    await pumpEventQueue();
    expect(calls, hasLength(1));

    add('b');
    await pumpEventQueue();
    expect((calls.last.arguments as Map)['title'], 'Baixando 2 torrents');

    await messenger.handlePlatformMessage(
      BackgroundTransfers.channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('pauseAll'),
      ),
      (_) {},
    );
    await pumpEventQueue();
    expect(controller.items.every((i) => i.paused), isTrue);
    expect(calls.last.method, 'stop');
  });

  test('mudança de rede vira "Aguardando Wi-Fi" na notificação', () async {
    add('a');
    await messenger.handlePlatformMessage(
      BackgroundTransfers.channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('wifiChanged', false),
      ),
      (_) {},
    );
    await pumpEventQueue();
    expect(calls.last.method, 'update');
    expect(calls.last.arguments, {
      'title': 'Debian',
      'text': 'Aguardando Wi-Fi',
      'progress': 50,
      'waiting': true,
    });
  });

  test('tenta de novo quando o Android recusa', () async {
    accept = false;
    add('a');
    await pumpEventQueue();
    accept = true;
    controller.refresh();
    await pumpEventQueue();
    controller.refresh();
    await pumpEventQueue();
    expect(calls.map((c) => c.method), ['update', 'update']);
  });
}
