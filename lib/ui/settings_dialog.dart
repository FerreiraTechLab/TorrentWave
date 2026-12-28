import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state/torrent_controller.dart';
import 'format.dart';

Future<void> showSettingsDialog(
  BuildContext context,
  TorrentController controller,
) => showDialog<void>(
  context: context,
  builder: (_) => _SettingsDialog(controller: controller),
);

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({required this.controller});

  final TorrentController controller;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late final _download = _field(widget.controller.downloadLimit);
  late final _upload = _field(widget.controller.uploadLimit);
  late String _path = widget.controller.savePath;
  late bool _wifiOnly = widget.controller.wifiOnly;

  TextEditingController _field(int limit) =>
      TextEditingController(text: '${limit ~/ 1024}');

  @override
  void dispose() {
    _download.dispose();
    _upload.dispose();
    super.dispose();
  }

  // Até 6 dígitos em KB/s, o que cabe no inteiro de 32 bits do libtorrent.
  int _bytes(TextEditingController field) =>
      (int.tryParse(field.text) ?? 0) * 1024;

  Future<void> _pickFolder() async {
    final path = await getDirectoryPath(initialDirectory: _path);
    if (path != null && mounted) setState(() => _path = path);
  }

  void _save() {
    widget.controller.setLimits(
      download: _bytes(_download),
      upload: _bytes(_upload),
    );
    if (_wifiOnly != widget.controller.wifiOnly) {
      widget.controller.setWifiOnly(_wifiOnly);
    }
    if (_path != widget.controller.savePath) {
      widget.controller.setSavePath(_path);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Configurações'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            const SizedBox(height: 4),
            if (widget.controller.canChooseWifiOnly)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Baixar só no Wi-Fi'),
                subtitle: Text(
                  _wifiOnly
                      ? 'Fora do Wi-Fi, os downloads esperam'
                      : 'Também usa os dados móveis',
                ),
                value: _wifiOnly,
                onChanged: (value) => setState(() => _wifiOnly = value),
              ),
            _limit('Limite de download', _download),
            _limit('Limite de upload', _upload),
            Text(
              'Pasta dos novos downloads',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(formatFolder(_path)),
            // No Android o seletor devolve um URI que o motor não sabe abrir.
            if (!Platform.isAndroid)
              OutlinedButton.icon(
                onPressed: _pickFolder,
                icon: const Icon(Icons.folder_open),
                label: const Text('Trocar pasta'),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _save, child: const Text('Salvar')),
    ],
  );

  Widget _limit(String label, TextEditingController field) => TextField(
    controller: field,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    decoration: InputDecoration(
      labelText: label,
      suffixText: 'KB/s',
      helperText: '0 = sem limite',
      border: const OutlineInputBorder(),
    ),
  );
}
