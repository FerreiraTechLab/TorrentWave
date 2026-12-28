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
  String? pending;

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

  Future<void> receive(WidgetTester tester, String link) async {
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
}
