import 'dart:io';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'data/session_store.dart';
import 'engine/libtorrent_engine.dart';
import 'platform/background_transfers.dart';
import 'state/torrent_controller.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final support = await getApplicationSupportDirectory();
    final downloads = await _defaultDownloads();
    final onWifi = Platform.isAndroid
        ? await BackgroundTransfers.watchWifi()
        : null;
    final controller = TorrentController(
      engine: LibtorrentEngine(),
      store: SessionStore(support),
      defaultSavePath: downloads,
      onWifi: onWifi,
    )..start();
    if (Platform.isAndroid) BackgroundTransfers(controller);
    runApp(TorrentWaveApp(controller: controller));
  } on Object catch (e) {
    runApp(_StartupError(message: '$e'));
  }
}

Future<String> _defaultDownloads() async {
  final base = Platform.isAndroid
      // Pasta própria do app: dispensa permissão de armazenamento.
      ? await getExternalStorageDirectory()
      : await getDownloadsDirectory();
  final root = base ?? await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(root.path, 'TorrentWave'));
  await dir.create(recursive: true);
  return dir.path;
}

class TorrentWaveApp extends StatefulWidget {
  const TorrentWaveApp({super.key, required this.controller});

  final TorrentController controller;

  @override
  State<TorrentWaveApp> createState() => _TorrentWaveAppState();
}

class _TorrentWaveAppState extends State<TorrentWaveApp> {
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
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TorrentWave',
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
