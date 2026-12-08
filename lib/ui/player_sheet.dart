import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'equalizer_sheet.dart';

/// The expanded Now Playing sheet (port of `NowPlayingComponents.kt`):
/// artwork, station title, status, transport row, sleep timer and the Tune
/// (equalizer) entry.
Future<void> showPlayerSheet(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _PlayerSheet(state: state),
  );
}

class _PlayerSheet extends StatelessWidget {
  const _PlayerSheet({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final np = state.nowPlaying;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (np.artworkUrl.isNotEmpty)
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.network(
                    np.artworkUrl,
                    width: 140,
                    height: 140,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const SizedBox(height: 24),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                np.displayTitle.isEmpty ? 'Live Radio' : np.displayTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (np.liveTrackTitle.isNotEmpty)
              Center(
                child: Text(np.liveTrackTitle,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.outline)),
              ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                np.streamFailed
                    ? 'STREAM ERROR'
                    : np.isBuffering
                        ? 'BUFFERING'
                        : np.isPlaying
                            ? (np.streamInfo ?? 'LIVE RADIO')
                            : 'PAUSED',
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.colorScheme.outline),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: state.stopPlayback,
                  icon: const Icon(Icons.stop),
                  tooltip: 'Stop',
                ),
                const SizedBox(width: 24),
                IconButton.filledTonal(
                  iconSize: 42,
                  onPressed: np.streamFailed
                      ? state.retryLastStream
                      : state.togglePlayback,
                  icon: Icon(np.streamFailed
                      ? Icons.refresh
                      : np.isPlaying
                          ? Icons.pause
                          : Icons.play_arrow),
                  tooltip: np.streamFailed ? 'Retry' : 'Play/Pause',
                ),
                const SizedBox(width: 24),
                IconButton(
                  onPressed: () => _showSleepTimerDialog(context, state),
                  icon: Icon(np.sleepTimerActive
                      ? Icons.bedtime
                      : Icons.bedtime_outlined),
                  tooltip: 'Sleep timer',
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                showEqualizerSheet(context, state);
              },
              icon: const Icon(Icons.tune),
              label: const Text('Tune (equalizer & sound boost)'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSleepTimerDialog(BuildContext context, AppState state) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sleep timer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.nowPlaying.sleepTimerActive
                ? 'A timer is currently active. Choosing a new duration replaces it.'
                : 'Pause radio playback automatically after:'),
            const SizedBox(height: 8),
            for (final minutes in const [15, 30, 45, 60, 90])
              FilledButton.tonal(
                onPressed: () {
                  state.startSleepTimer(minutes);
                  Navigator.of(context).pop();
                },
                child: Text('$minutes minutes'),
              ),
          ],
        ),
        actions: [
          if (state.nowPlaying.sleepTimerActive)
            TextButton(
              onPressed: () {
                state.cancelSleepTimer();
                Navigator.of(context).pop();
              },
              child: const Text('Cancel timer'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
