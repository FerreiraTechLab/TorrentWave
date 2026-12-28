import 'package:material_ui/material_ui.dart';

import '../state/torrent_controller.dart';
import 'format.dart';

class DetailsView extends StatelessWidget {
  const DetailsView({
    super.key,
    required this.controller,
    required this.item,
    this.onRemoved,
  });

  final TorrentController controller;
  final TorrentItem item;
  final VoidCallback? onRemoved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = item.snapshot;
    final files = controller.filesOf(item);
    final wanted = {
      for (final f in files)
        if (f.wanted) f.index,
    };
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SelectableText(item.name, style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        if (item.error.isNotEmpty) ...[
          Text(
            errorLabel(item.error),
            style: TextStyle(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 12),
        ],
        _Info(
          'Situação',
          statusLabel(item, waitingForWifi: controller.waitingForWifi),
        ),
        _Info('Progresso', formatPercent(s.progress)),
        _Info('Tamanho', s.wanted > 0 ? formatBytes(s.wanted) : '—'),
        _Info('Peers', '${s.peers} (${s.seeds} seeds)'),
        _Info('Pasta', formatFolder(item.record.savePath)),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _confirmRemove(context),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remover'),
          ),
        ),
        const SizedBox(height: 20),
        Text('Arquivos', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        if (files.isEmpty)
          const Text('A lista aparece quando os metadados chegarem.')
        else
          for (final f in files)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: f.wanted,
              title: Text(f.path),
              subtitle: Text(
                '${formatBytes(f.size)}  ·  '
                '${formatPercent(f.size == 0 ? 1 : f.done / f.size)}',
              ),
              onChanged: (value) => controller.setWantedFiles(
                item,
                value! ? {...wanted, f.index} : ({...wanted}..remove(f.index)),
              ),
            ),
      ],
    );
  }

  Future<void> _confirmRemove(BuildContext context) async {
    var deleteFiles = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Remover torrent?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: deleteFiles,
                title: const Text('Apagar também os arquivos baixados'),
                onChanged: (v) => setState(() => deleteFiles = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remover'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    controller.remove(item, deleteFiles: deleteFiles);
    onRemoved?.call();
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(child: SelectableText(value)),
      ],
    ),
  );
}
