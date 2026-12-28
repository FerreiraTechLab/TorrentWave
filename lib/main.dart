import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/session_store.dart';
import 'engine/libtorrent_engine.dart';
import 'platform/background_transfers.dart';
import 'platform/download_folder.dart';
import 'platform/incoming_links.dart';
import 'state/torrent_controller.dart';
import 'ui/add_dialog.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final support = await getApplicationSupportDirectory();
    final downloads = await defaultDownloadFolder();
    final onWifi = Platform.isAndroid
        ? await BackgroundTransfers.watchWifi()
        : null;
    final controller = TorrentController(
      engine: LibtorrentEngine(),
      store: SessionStore(support),
      defaultSavePath: downloads,
      onWifi: onWifi,
    )..start();
    if (Platform.isAndroid) {
      BackgroundTransfers(controller);
      controller.onFinished = indexDownloads;
    }
    runApp(TorrentWaveApp(controller: controller));
  } on Object catch (e) {
    runApp(_StartupError(message: '$e'));
  }
}

class TorrentWaveApp extends StatefulWidget {
  const TorrentWaveApp({super.key, required this.controller});

  final TorrentController controller;

  @override
  State<TorrentWaveApp> createState() => _TorrentWaveAppState();
}

class _TorrentWaveAppState extends State<TorrentWaveApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // No Android o sistema pode encerrar o processo depois disto sem avisar.
      onHide: widget.controller.saveProgress,
      onExitRequested: () async {
        widget.controller.close();
        return AppExitResponse.exit;
      },
    );
    if (const {
      TargetPlatform.android,
      TargetPlatform.linux,
      TargetPlatform.windows,
    }.contains(defaultTargetPlatform)) {
      // Só depois do primeiro quadro existe onde mostrar o diálogo.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => IncomingLinks.listen(
          onMagnet: (link) => _confirm(link: link),
          onTorrentFile: (bytes) => _confirm(torrent: bytes),
        ),
      );
    }
  }

  /// Só preenche o diálogo: uma página não pode iniciar downloads sozinha.
  void _confirm({String? link, Uint8List? torrent}) {
    final context = _navigator.currentContext;
    if (context == null) return;
    showAddDialog(context, widget.controller, link: link, torrent: torrent);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TorrentWave',
    navigatorKey: _navigator,
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: HomePage(controller: widget.controller),
  );
}

ThemeData _theme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF00798C),
    brightness: brightness,
  ),
);

class _StartupError extends StatelessWidget {
  const _StartupError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: SelectableText(
            'O TorrentWave não conseguiu iniciar.\n\n$message',
          ),
        ),
      ),
    ),
  );
}
