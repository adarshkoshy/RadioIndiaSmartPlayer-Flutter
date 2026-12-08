import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../widgets.dart';

/// The Favourites tab: favourite stations from the local catalogue plus
/// recently played, with play / unfavourite / edit.
class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final favorites = state.nativeFavorites;
    final recents = state.recentStreams.take(5).toList();

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: const Text('Favourites')),
          if (favorites.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'Star stations in Discover or tap the heart while playing.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final station = favorites[i];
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
                          [station.region, station.language]
                              .where((s) => s.isNotEmpty)
                              .join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => state.removeFavorite(station),
                        ),
                        onTap: () => state.playNativeStation(station),
                      ),
                    );
                  },
                  childCount: favorites.length,
                ),
              ),
            ),
          if (recents.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text('Recent stations',
                    style: theme.textTheme.titleSmall),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final station = recents[i];
                    return Card(
                      child: ListTile(
                        dense: true,
                        leading: StationArtwork(
                          url: station.artworkUrl,
                          title: station.title,
                          size: 40,
                          borderRadius: 10,
                        ),
                        title: Text(station.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => state.playNativeStation(station),
                      ),
                    );
                  },
                  childCount: recents.length,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
