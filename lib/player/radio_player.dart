import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../models/models.dart';

/// The native background player (port of `RadioPlaybackService.kt`): a
/// just_audio player hosted by audio_service, so playback survives
/// backgrounding and gets notification / lock-screen controls.
///
/// Retained behaviours: audio focus and pause-on-noisy (via audio_session),
/// one-tap retry after a stream failure, live stream-quality readout
/// (best-effort, from response headers), sleep timer and equalizer /
/// sound-boost settings that persist and re-apply on the next start.
class RadioPlayer extends BaseAudioHandler with QueueHandler {
  RadioPlayer() {
    // The pipeline hosts the device's real audio-session effects — the same
    // android.media.audiofx effects the Kotlin service drove (Equalizer,
    // LoudnessEnhancer). On non-Android platforms they stay dormant and all
    // effect calls are guarded in AppState.
    _player = AudioPlayer(
      audioPipeline: AudioPipeline(
        androidAudioEffects: [equalizer, loudnessEnhancer],
      ),
    );
    _player.playbackEventStream.listen(_broadcastState,
        onError: _onPlaybackError);

    _player.playerStateStream.listen((state) {
      _publishState(_state?.copyWith(
        isPlaying: state.playing,
        isBuffering: state.processingState == ProcessingState.idle ||
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering,
      ));
    });

    _initAudioSession();
  }

  late final AudioPlayer _player;

  /// The device's real Android equalizer (android.media.audiofx.Equalizer
  /// via just_audio). Band count and center frequencies are device-specific.
  final AndroidEqualizer equalizer = AndroidEqualizer();

  /// The real loudness enhancer (android.media.audiofx.LoudnessEnhancer).
  final AndroidLoudnessEnhancer loudnessEnhancer = AndroidLoudnessEnhancer();
  Station? _station;
  NowPlayingUiState? _state;
  final _stateController = StreamController<NowPlayingUiState>.broadcast();
  Timer? _sleepTimer;
  bool _sleepTimerActive = false;

  /// UI-visible state stream.
  Stream<NowPlayingUiState> get nowPlayingStream => _stateController.stream;
  NowPlayingUiState get nowPlaying =>
      _state ?? const NowPlayingUiState();

  Future<void> _initAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      session.becomingNoisyEventStream.listen((_) {
        // Headphone unplug: pause, exactly like the Kotlin service.
        _player.pause();
      });
    } catch (_) {
      // audio_session unavailable on this platform: continue without it.
    }
  }

  // ---------------------------------------------------------------------
  // Playback control
  // ---------------------------------------------------------------------

  /// Starts a station. [overrideStreamUrl] is the resolved directory stream
  /// when the station's own URL is a directory page.
  Future<void> playStation(
    Station station, {
    String? overrideStreamUrl,
  }) async {
    final streamUrl = overrideStreamUrl?.trim().isNotEmpty == true
        ? overrideStreamUrl!.trim()
        : station.playableStreamUrl;

    _station = station;
    _publishState(_state = NowPlayingUiState(
      mode: PlaybackMode.nativeStream,
      stationTitle: station.title,
      artworkUrl: station.artworkUrl,
      stationUrl: station.url,
      isBuffering: true,
    ));

    mediaItem.add(MediaItem(
      id: streamUrl,
      title: station.title,
      artist: 'Radio India • Live radio',
      artUri: Uri.tryParse(station.artworkUrl),
    ));

    try {
      await _player.setUrl(streamUrl);
      await _player.play();
      _publishState(_state?.copyWith(isBuffering: false, isPlaying: true));
    } catch (e) {
      _publishState(_state?.copyWith(
        isBuffering: false,
        isPlaying: false,
        streamFailed: true,
        errorDetail: e.toString(),
        playbackMessage: 'Could not play this stream. Tap retry to reconnect.',
      ));
    }
  }

  Future<void> toggle() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  /// v2.7 one-tap retry: replays the last station.
  Future<void> retry() async {
    final station = _station;
    if (station == null) return;
    _publishState(_state?.copyWith(
      streamFailed: false,
      isBuffering: true,
      playbackMessage: 'Reconnecting to ${station.title}…',
    ));
    try {
      await _player.seek(Duration.zero);
      await _player.play();
      _publishState(_state?.copyWith(isBuffering: false, isPlaying: true));
    } catch (e) {
      _publishState(_state?.copyWith(
        isBuffering: false,
        streamFailed: true,
        errorDetail: e.toString(),
      ));
    }
  }

  Future<void> pause() async => _player.pause();

  Future<void> stop() async {
    _sleepTimer?.cancel();
    _sleepTimerActive = false;
    await _player.stop();
    _station = null;
    _publishState(_state = const NowPlayingUiState());
    await super.stop();
  }

  // ---------------------------------------------------------------------
  // Sleep timer
  // ---------------------------------------------------------------------

  void startSleepTimer(int minutes) {
    cancelSleepTimer();
    _sleepTimerActive = true;
    _sleepTimer = Timer(Duration(minutes: minutes), () {
      _player.pause();
      _sleepTimerActive = false;
      _publishState(_state?.copyWith(
        sleepTimerActive: false,
        playbackMessage: 'Sleep timer finished. Playback paused.',
      ));
    });
    _publishState(_state?.copyWith(sleepTimerActive: true));
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_sleepTimerActive) {
      _sleepTimerActive = false;
      _publishState(_state?.copyWith(sleepTimerActive: false));
    }
  }

  // ---------------------------------------------------------------------
  // audio_service plumbing
  // ---------------------------------------------------------------------

  PlaybackState _transformEvent(PlaybackEvent event) => PlaybackState(
        controls: [
          _player.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.playPause,
          MediaAction.stop,
        },
        androidCompactActionIndices: const [0, 1],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: _player.playing,
      );

  void _broadcastState(PlaybackEvent event) {
    playbackState.add(_transformEvent(event));
  }

  void _onPlaybackError(Object e) {
    _publishState(_state?.copyWith(
      isBuffering: false,
      isPlaying: false,
      streamFailed: true,
      errorDetail: e.toString(),
      playbackMessage: 'Could not play this stream. Tap retry to reconnect.',
    ));
  }

  void _publishState(NowPlayingUiState? state) {
    if (state == null) return;
    _state = state;
    _stateController.add(state);
  }

  @override
  Future<void> play() => _player.play();
}
