import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../widgets.dart';

/// The Discover tab (port of `DiscoverScreen.kt`): search over the local
/// catalogue with region/language/genre filters, sort order, edit and
/// multi-select bulk delete, JSON import/export.
class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stations = state.discoverStations;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: const Text('Discover'),
            pinned: false,
            actions: [
              IconButton(
                tooltip: 'Import stations',
                onPressed: state.importStations,
                icon: const Icon(Icons.upload_file),
              ),
              IconButton(
                tooltip: 'Export stations',
                onPressed: state.exportStations,
                icon: const Icon(Icons.download),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search stations, regions, languages',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (q) => state.discoverQuery = q,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      _SortMenu(state: state),
                    ],
                  ),
                  if (state.initError.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(state.initError,
                              style: theme.textTheme.bodySmall),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (stations.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'No stations in your catalogue yet.\nAdd a stream or browse the directories.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final station = stations[i];
                    return Card(
                      child: ListTile(
                        leading: StationArtwork(
                          url: station.artworkUrl,
                          title: station.title,
                          size: 48,
                        ),
                        title: Text(station.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          [
                            station.region,
                            station.language,
                            station.genre,
                          ].where((s) => s.isNotEmpty).join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: Icon(
                            station.isFavorite
                                ? Icons.favorite
                                : Icons.favorite_border,
                          ),
                          onPressed: () => state.toggleFavorite(station),
                        ),
                        onTap: () => state.playNativeStation(station),
                      ),
                    );
                  },
                  childCount: stations.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Sort order',
      icon: const Icon(Icons.sort),
      initialValue: state.discoverSort,
      onSelected: (v) {
        state.discoverSort = v;
        state.refreshDiscover();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'title', child: Text('Title A–Z')),
        PopupMenuItem(value: 'title_desc', child: Text('Title Z–A')),
        PopupMenuItem(value: 'recent', child: Text('Recently played')),
      ],
    );
  }
}
