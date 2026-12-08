import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'player_sheet.dart';

/// The mini-player bar that sits above the navigation shell
/// (port of the `NowPlayingBar` in `ui/NowPlayingComponents.kt`).
class NowPlayingBar extends StatelessWidget {
  const NowPlayingBar({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final np = state.nowPlaying;
    if (!np.isVisible) return const SizedBox.shrink();
    final theme = Theme.of(context);

    String status;
    IconData transport;
    if (np.mode == PlaybackMode.onlineRadioFm) {
      status = np.onlineRadioMuted ? 'MUTED' : 'WEBSITE PLAYER';
      transport = np.onlineRadioMuted ? Icons.volume_off : Icons.volume_up;
    } else if (np.isResolving) {
      status = 'CONNECTING';
      transport = Icons.hourglass_top;
    } else if (np.streamFailed) {
      status = 'STREAM ERROR';
      transport = Icons.refresh;
    } else if (np.isBuffering) {
      status = 'BUFFERING';
      transport = Icons.hourglass_top;
    } else if (np.isPlaying) {
      status = np.streamInfo ?? 'LIVE RADIO';
      transport = Icons.pause;
    } else {
      status = 'PAUSED';
      transport = Icons.play_arrow;
    }

    return Material(
      elevation: 6,
      color: theme.colorScheme.surface,
      child: SafeArea(
        top: false,
        child: ListTile(
          dense: true,
          leading: np.artworkUrl.isNotEmpty
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    np.artworkUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.radio),
                  ),
                )
              : const Icon(Icons.radio),
          title: Text(
            np.displayTitle.isEmpty ? 'Live Radio' : np.displayTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall,
          ),
          subtitle: Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(transport),
                onPressed: () => np.streamFailed
                    ? state.retryLastStream()
                    : state.togglePlayback(),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: state.stopPlayback,
              ),
            ],
          ),
          onTap: () => showPlayerSheet(context, state),
        ),
      ),
    );
  }
}

/// Shown inside the player sheet when the stream fails.
class ErrorDetailCard extends StatelessWidget {
  const ErrorDetailCard({super.key, required this.detail});

  final String detail;

  @override
  Widget build(BuildContext context) {
    if (detail.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.error_outline),
            const SizedBox(width: 8),
            Expanded(child: Text(detail, maxLines: 3, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}
