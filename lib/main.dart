import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'state/app_state.dart';
import 'data/app_prefs.dart';
import 'player/radio_player.dart';
import 'ui/theme.dart';
import 'ui/screens.dart';

/// Bulletproof entry point: `runApp` fires immediately — every plugin (prefs,
/// DB, player) initializes asynchronously inside AppState, guarded, so a
/// failing plugin shows an error card instead of a black screen.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RadioIndiaApp());
}

class RadioIndiaApp extends StatelessWidget {
  const RadioIndiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Radio India Smart Player',
      debugShowCheckedModeBanner: false,
      theme: StudioTheme.light(),
      darkTheme: StudioTheme.dark(),
      themeMode: ThemeMode.system,
      home: const AppBootstrap(),
    );
  }
}

/// Creates the state layer as soon as the plugins are ready; async work is
/// fully guarded so a failing plugin shows an error card, never a crash.
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  AppState? _state;
  String? _bootstrapError;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final player = await _createPlayer();
      final state = AppState(prefs: AppPrefs(prefs), player: player);
      if (!mounted) return;
      setState(() => _state = state);
    } catch (e) {
      if (!mounted) return;
      setState(() => _bootstrapError = '$e');
    }
  }

  /// Hosts the player in audio_service so playback survives backgrounding
  /// and gets notification / lock-screen controls (port of the Kotlin
  /// foreground service). If audio_service is unavailable (e.g. desktop debug
  /// run), playback still works — just without the background service.
  Future<RadioPlayer> _createPlayer() async {
    try {
      return await AudioService.init(
        builder: () => RadioPlayer(),
        config: const AudioServiceConfig(
          androidNotificationChannelId:
              'in.radioindia.smartplayer.playback',
          androidNotificationChannelName: 'Radio playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
    } catch (_) {
      return RadioPlayer();
    }
  }

  @override
  void dispose() {
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_bootstrapError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Something failed to start',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  _bootstrapError!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    setState(() => _bootstrapError = null);
                    _bootstrap();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final state = _state;
    if (state == null) {
      // Warm studio splash while plugins spin up — never a black screen.
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.radio,
                  size: 64, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              const CircularProgressIndicator(strokeWidth: 2.5),
            ],
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) => AppShell(state: state),
    );
  }
}
