import 'package:material_ui/material_ui.dart';

import '../state/torrent_controller.dart';
import 'add_dialog.dart';
import 'details_view.dart';
import 'format.dart';
import 'settings_dialog.dart';
import 'torrent_tile.dart';

enum TorrentFilter {
  all('Todos', Icons.waves),
  active('Baixando', Icons.downloading),
  complete('Concluídos', Icons.check_circle_outline),
  paused('Pausados', Icons.pause_circle_outline);

  const TorrentFilter(this.label, this.icon);

  final String label;
  final IconData icon;

  bool matches(TorrentItem item) => switch (this) {
    all => true,
    active => !item.paused && !item.snapshot.isComplete,
    complete => item.snapshot.isComplete,
    paused => item.paused && !item.snapshot.isComplete,
  };
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});

  final TorrentController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _wideBreakpoint = 840.0;

  TorrentFilter _filter = TorrentFilter.all;
  String? _selected;

  TorrentController get _controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final list = _buildList(wide);
        return Scaffold(
          appBar: AppBar(
            title: const Text('TorrentWave'),
            actions: [
              _Rates(controller: _controller),
              IconButton(
                tooltip: 'Configurações',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => showSettingsDialog(context, _controller),
              ),
              const SizedBox(width: 8),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showAddDialog(context, _controller),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar'),
          ),
          body: SafeArea(
            child: wide
                ? Row(
                    children: [
                      NavigationRail(
                        labelType: NavigationRailLabelType.all,
                        selectedIndex: _filter.index,
                        onDestinationSelected: (i) =>
                            setState(() => _filter = TorrentFilter.values[i]),
                        destinations: [
                          for (final f in TorrentFilter.values)
                            NavigationRailDestination(
                              icon: Icon(f.icon),
                              label: Text(f.label),
                            ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(flex: 3, child: list),
                      if (_controller.find(_selected) case final item?) ...[
                        const VerticalDivider(width: 1),
                        Expanded(
                          flex: 2,
                          child: DetailsView(
                            key: ValueKey(item.hash),
                            controller: _controller,
                            item: item,
                          ),
                        ),
                      ],
                    ],
                  )
                : Column(
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          spacing: 8,
                          children: [
                            for (final f in TorrentFilter.values)
                              ChoiceChip(
                                label: Text(f.label),
                                selected: f == _filter,
                                onSelected: (_) => setState(() => _filter = f),
                              ),
                          ],
                        ),
                      ),
                      Expanded(child: list),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildList(bool wide) {
    final items = _controller.items.where(_filter.matches).toList();
    if (items.isEmpty) return _EmptyState(filter: _filter);
    return ListView.separated(
      // Espaço extra no fim para o botão flutuante não cobrir o último item.
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final item = items[i];
        return TorrentTile(
          key: ValueKey(item.hash),
          item: item,
          waitingForWifi: _controller.waitingForWifi,
          selected: wide && item.hash == _selected,
          onTogglePause: () => _controller.setPaused(item, !item.paused),
          onTap: () => wide
              ? setState(
                  () => _selected = _selected == item.hash ? null : item.hash,
                )
              : _openDetails(item),
        );
      },
    );
  }

  void _openDetails(TorrentItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Detalhes')),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => DetailsView(
                controller: _controller,
                item: item,
                onRemoved: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rates extends StatelessWidget {
  const _Rates({required this.controller});

  final TorrentController controller;

  @override
  Widget build(BuildContext context) => Text(
    '↓ ${formatRate(controller.totalDownloadRate)}\n'
    '↑ ${formatRate(controller.totalUploadRate)}',
    textAlign: TextAlign.end,
    style: Theme.of(context).textTheme.labelSmall
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter});

  final TorrentFilter filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = filter == TorrentFilter.all;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(filter.icon, size: 56, color: theme.colorScheme.primary),
            Text(
              first ? 'Nenhum torrent ainda' : 'Nada por aqui',
              style: theme.textTheme.titleMedium,
            ),
            if (first)
              const Text(
                'Adicione um link magnet ou um arquivo .torrent.',
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }
}
