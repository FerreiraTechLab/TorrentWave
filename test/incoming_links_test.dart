import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torrentwave/data/session_store.dart';
import 'package:torrentwave/main.dart';
import 'package:torrentwave/platform/incoming_links.dart';
import 'package:torrentwave/state/torrent_controller.dart';

import 'fake_engine.dart';

void main() {
  late Directory dir;
  late TorrentController controller;
  Object? pending;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tw_links');
    controller = TorrentController(
      engine: FakeEngine(),
      store: SessionStore(dir),
      defaultSavePath: '/downloads',
      onWifi: true,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// `pumpAndSettle` não serve: buscar metadados anima sem parar.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> start(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      IncomingLinks.channel,
      (_) async {
        final link = pending;
        pending = null;
        return link;
      },
    );
    await tester.pumpWidget(TorrentWaveApp(controller: controller));
    await settle(tester);
  }

  Future<void> receive(WidgetTester tester, Object link) async {
    pending = link;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      IncomingLinks.channel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('linkAvailable'),
      ),
      (_) {},
    );
    await settle(tester);
  }

  final confirm = find.widgetWithText(FilledButton, 'Adicionar');

  testWidgets('link que abriu o app só é adicionado ao confirmar', (
    tester,
  ) async {
    pending = 'magnet:?xt=urn:btih:abc&dn=Debian+13%20netinst';
    await start(tester);
    expect(find.text('Debian 13 netinst'), findsOneWidget);
    expect(controller.items, isEmpty);
    await tester.tap(confirm);
    await settle(tester);
    expect(controller.items.single.hash, 'abc');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('link com o app aberto; repetido e malformado', (tester) async {
    await start(tester);
    expect(find.byType(AlertDialog), findsNothing);
    await receive(tester, 'magnet:?xt=urn:btih:abc&dn=%E0%A4%A');
    await tester.tap(confirm);
    await settle(tester);
    expect(controller.items, hasLength(1));

    await receive(tester, 'magnet:?xt=urn:btih:abc');
    await tester.tap(confirm);
    await settle(tester);
    expect(find.textContaining('já está na lista'), findsOneWidget);
    expect(controller.items, hasLength(1));
  });

  testWidgets('arquivo .torrent por bytes ou caminho pede confirmação', (
    tester,
  ) async {
    pending = Uint8List.fromList(utf8.encode('abc|Pacote A'));
    await start(tester);
    expect(find.text('Pacote A'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(controller.items, isEmpty);
    await tester.tap(confirm);
    await settle(tester);
    expect(controller.items.single.name, 'Pacote A');

    final file = File('${dir.path}/b.torrent')
      ..writeAsStringSync('def|Pacote B');
    // A leitura é E/S de verdade, que o relógio falso dos testes não avança.
    await tester.runAsync(() async {
      await receive(tester, file.path);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(tester);
    expect(find.text('Pacote B'), findsOneWidget);
    expect(file.existsSync(), isTrue);
  });

  testWidgets('arquivo inválido explica e não deixa adicionar', (tester) async {
    pending = Uint8List(0);
    await start(tester);
    expect(find.textContaining('não pôde ser lido'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });
}
