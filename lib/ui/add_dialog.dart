import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../state/torrent_controller.dart';

Future<void> showAddDialog(
  BuildContext context,
  TorrentController controller,
) => showDialog<void>(
  context: context,
  builder: (_) => _AddDialog(controller: controller),
);

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.controller});

  final TorrentController controller;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _magnet = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _magnet.dispose();
    super.dispose();
  }

  void _submitMagnet() {
    if (!_magnet.text.trim().toLowerCase().startsWith('magnet:')) {
      setState(() => _error = 'Cole um link que comece com "magnet:".');
      return;
    }
    _run(() => widget.controller.addMagnet(_magnet.text));
  }

  Future<void> _pickFile() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          // O Android não conhece a extensão .torrent e esconderia os arquivos.
          if (!Platform.isAndroid)
            const XTypeGroup(label: 'Torrent', extensions: ['torrent']),
        ],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      _run(() => widget.controller.addTorrentBytes(bytes));
    } on Exception catch (e) {
      if (mounted) setState(() => _error = 'Não foi possível abrir: $e');
    }
  }

  void _run(void Function() add) {
    try {
      add();
      Navigator.pop(context);
    } on Exception catch (e) {
      setState(() => _error = 'Não foi possível adicionar: $e');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Adicionar torrent'),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          TextField(
            controller: _magnet,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitMagnet(),
            decoration: InputDecoration(
              labelText: 'Link magnet',
              border: const OutlineInputBorder(),
              errorText: _error,
              errorMaxLines: 4,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _pickFile,
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Escolher arquivo .torrent'),
          ),
          Text(
            'Salvar em: ${widget.controller.savePath}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _submitMagnet, child: const Text('Adicionar')),
    ],
  );
}
