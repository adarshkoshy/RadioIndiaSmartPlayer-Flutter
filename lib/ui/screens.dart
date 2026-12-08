import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'now_playing_bar.dart';
import 'screens/discover_screen.dart';
import 'screens/favourites_screen.dart';
import 'screens/fm_screen.dart';
import 'screens/listen_screen.dart';
import 'screens/regions_screen.dart';

/// App shell: navigation bar with five destinations + the Now Playing bar
/// (port of `AdaptiveAppShell.kt` / MainActivity's Scaffold).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: switch (state.tab) {
              AppTab.listen => ListenScreen(state: state),
              AppTab.discover => DiscoverScreen(state: state),
              AppTab.regions => RegionsScreen(state: state),
              AppTab.favourites => FavouritesScreen(state: state),
              AppTab.fmRadio => FmScreen(state: state),
            },
          ),
          NowPlayingBar(state: state),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: state.tab.index,
        onDestinationSelected: (i) =>
            state.switchTab(AppTab.values[i]),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.play_circle_outline), label: 'Listen'),
          NavigationDestination(
              icon: Icon(Icons.explore_outlined), label: 'Discover'),
          NavigationDestination(
              icon: Icon(Icons.public_outlined), label: 'Regions'),
          NavigationDestination(
              icon: Icon(Icons.favorite_border), label: 'Favourites'),
          NavigationDestination(
              icon: Icon(Icons.settings_input_antenna), label: 'FM Radio'),
        ],
      ),
    );
  }
}
