import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torrentwave/data/session_store.dart';
import 'package:torrentwave/state/torrent_controller.dart';
import 'package:torrentwave/ui/home_page.dart';

import 'fake_engine.dart';

void main() {
  late Directory dir;
  late FakeEngine engine;
  late TorrentController controller;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tw_ui');
    engine = FakeEngine();
    controller = TorrentController(
      engine: engine,
      store: SessionStore(dir),
      defaultSavePath: '/downloads',
      onWifi: true,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: HomePage(controller: controller)),
    );
  }

  void addDebian() =>
      controller.addTorrentBytes(Uint8List.fromList(utf8.encode('abc|Debian')));

  for (final (name, size) in [
    ('celular', const Size(360, 740)),
    ('PC', const Size(1280, 720)),
  ]) {
    testWidgets('$name: lista, detalhes, arquivos e remoção', (tester) async {
      await pump(tester, size);
      expect(find.text('Nenhum torrent ainda'), findsOneWidget);

      addDebian();
      await tester.pump();
      expect(find.text('50,0%'), findsOneWidget);
      expect(find.textContaining('faltam 4 s'), findsOneWidget);

      await tester.tap(find.text('Debian'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('arquivo1.iso'));
      await tester.pump();
      expect(engine.wanted[1], {0});

      await tester.tap(find.text('Remover'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remover'));
      await tester.pumpAndSettle();
      expect(engine.removed, [(1, false)]);
      expect(find.text('Nenhum torrent ainda'), findsOneWidget);
    });
  }

  testWidgets('pausa pelo botão e filtra', (tester) async {
    addDebian();
    await pump(tester, const Size(360, 740));
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(controller.items.single.paused, isTrue);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Baixando'));
    await tester.pump();
    expect(find.text('Debian'), findsNothing);
  });

  testWidgets('avisa que aguarda Wi-Fi e libera nas configurações', (
    tester,
  ) async {
    addDebian();
    controller.setOnWifi(false);
    await pump(tester, const Size(360, 740));
    expect(find.textContaining('Aguardando Wi-Fi'), findsOneWidget);
    await tester.tap(find.byTooltip('Configurações'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baixar só no Wi-Fi'));
    await tester.pump();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(controller.wifiOnly, isFalse);
    expect(find.textContaining('Aguardando Wi-Fi'), findsNothing);
  });

  testWidgets('link inválido mostra o erro sem fechar', (tester) async {
    await pump(tester, const Size(360, 740));
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'http://x');
    await tester.tap(find.widgetWithText(FilledButton, 'Adicionar'));
    await tester.pump();
    expect(find.textContaining('comece com "magnet:"'), findsOneWidget);
  });
}
