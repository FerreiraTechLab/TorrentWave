import 'package:material_ui/material_ui.dart';

import '../engine/torrent_engine.dart';
import '../state/torrent_controller.dart';
import 'format.dart';

class TorrentTile extends StatelessWidget {
  const TorrentTile({
    super.key,
    required this.item,
    required this.selected,
    required this.waitingForWifi,
    required this.onTap,
    required this.onTogglePause,
  });

  final TorrentItem item;
  final bool selected;
  final bool waitingForWifi;
  final VoidCallback onTap;
  final VoidCallback onTogglePause;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final s = item.snapshot;
    final failed = item.error.isNotEmpty;
    final stopped = item.paused || waitingForWifi;
    final details = [
      statusLabel(item, waitingForWifi: waitingForWifi),
      if (failed) errorLabel(item.error),
      if (!failed && s.wanted > 0)
        s.isComplete
            ? formatBytes(s.wanted)
            : '${formatBytes(s.done)} de ${formatBytes(s.wanted)}',
      if (!failed && !stopped) ...[
        if (s.downloadRate > 0) '↓ ${formatRate(s.downloadRate)}',
        if (s.uploadRate > 0) '↑ ${formatRate(s.uploadRate)}',
        '${s.peers} peers',
        if (s.eta case final eta?) 'faltam ${formatEta(eta)}',
      ],
    ];
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: selected ? colors.secondaryContainer : colors.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          formatPercent(s.progress),
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: s.phase == TorrentPhase.metadata && !stopped
                          ? null
                          : s.progress,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                      color: failed
                          ? colors.error
                          : stopped
                          ? colors.outline
                          : s.isComplete
                          ? colors.tertiary
                          : colors.primary,
                    ),
                    Text(
                      details.join('  ·  '),
                      maxLines: failed ? 4 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: failed ? colors.error : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: item.paused ? 'Retomar' : 'Pausar',
                onPressed: item.engineId == null ? null : onTogglePause,
                icon: Icon(item.paused ? Icons.play_arrow : Icons.pause),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
