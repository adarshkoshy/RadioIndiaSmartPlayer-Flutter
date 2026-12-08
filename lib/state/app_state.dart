import 'dart:async';

import 'package:flutter/foundation.dart';

import '../catalog/source_registry.dart';
import '../catalog/web_catalog.dart';
import '../data/app_prefs.dart';
import '../data/station_db.dart';
import '../fm/fm_capability.dart';
import '../models/models.dart';
import '../player/online_radio_host.dart';
import '../player/radio_player.dart';

import '../transfer/station_transfer.dart';

/// The app orchestrator: a port of `MainActivity.kt`'s state machine
/// (navigation, catalog browsing, station resolution, playback modes,
/// favourites, equalizer settings, sleep timer).
///
/// All async work is guarded — nothing in the constructor blocks or throws:
/// the UI renders immediately and fills in as data arrives.
class AppState extends ChangeNotifier {
  AppState({required this.prefs, required this.player}) {
    _playerSubscription = player.nowPlayingStream.listen(_mergePlayerState);
    _scheduleInit();
  }

  final AppPrefs prefs;
  final RadioPlayer player;

  late final StreamSubscription<NowPlayingUiState> _playerSubscription;

  // ------------------------- navigation -------------------------
  AppTab tab = AppTab.listen;

  // ------------------------- stations -------------------------
  List<Station> nativeStations = [];
  List<Station> get nativeFavorites =>
      nativeStations.where((s) => s.isFavorite).toList();
  List<Station> get recentStreams {
    final played = nativeStations.where((s) => s.lastPlayedAt > 0).toList()
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    return played;
  }

  Station? resumeStation;

  // ------------------------- catalog browsing -------------------------
  String activeSourceId = 'radioindia';
  WebSource get activeSource => SourceRegistry.byId(activeSourceId);
  String catalogUrl = '';
  String catalogTitle = '';
  bool catalogLoading = false;
  List<WebStation> webStations = [];
  String catalogStatus = '';
  String catalogQuery = '';
  WebStation? resolvingStation;
  List<String> resolvedStreamCandidates = [];
  int resolvedStreamCandidateIndex = 0;
  final Map<String, List<String>> resolvedStreamsByPageUrl = {};

  // ------------------------- OnlineRadioFM -------------------------
  late final OnlineRadioFmHost onlineRadioHost = OnlineRadioFmHost(
    onTitleChanged: (title) {
      nowPlaying = nowPlaying.copyWith(stationTitle: title);
      notifyListeners();
    },
    onPlaybackStateChanged: (state) {
      nowPlaying = nowPlaying.copyWith(
        isPlaying: state == 'playing',
        isBuffering: state == 'buffering',
      );
      notifyListeners();
    },
  );

  // ------------------------- now playing -------------------------
  NowPlayingUiState nowPlaying = const NowPlayingUiState();

  // ------------------------- equalizer / fx -------------------------
  bool eqEnabled = false;
  int eqPresetIndex = -1;
  List<int> eqBandLevels = [];
  int bassBoostLevel = 0;
  int stereoWidthLevel = 0;
  int loudnessBoostLevel = 0;

  /// Device-reported equalizer bands (count + center frequencies in Hz,
  /// or milliHz on some Android builds). Populated at init when the
  /// device exposes an equalizer; defaults match the classic 5-band phone EQ.
  int eqDeviceBandCount = 5;
  List<double> eqDeviceBandFrequencies = const [];

  /// The native app's preset bank — names in the original order, band
  /// levels in milliBels (approximation of the native preset constants,
  /// applied to the first five device bands).
  static const eqPresetNames = [
    'Normal',
    'Classical',
    'Dance',
    'Flat',
    'Folk',
    'Heavy Metal',
    'Hip Hop',
    'Jazz',
    'Pop',
    'Rock',
  ];

  static const _eqPresetBands = <List<int>>[
    [0, 0, 0, 0, 0], // Normal
    [400, 300, -100, 300, 400], // Classical
    [500, 100, -100, 300, 400], // Dance
    [0, 0, 0, 0, 0], // Flat
    [200, 300, 100, 200, 100], // Folk
    [400, 200, -200, 200, 500], // Heavy Metal
    [500, 300, -100, 200, 300], // Hip Hop
    [300, 200, -100, 200, 400], // Jazz
    [-100, 300, 400, 300, -100], // Pop
    [500, 300, -100, 300, 500], // Rock
  ];


  /// Applies the persisted equalizer settings to the device's real
  /// audio-session effects, best-effort and guarded: on non-Android
  /// platforms (or if the effect attach fails) the settings still persist
  /// and re-apply if the app moves back to the native build.
  Future<void> _applyAudioEffects() async {
    _readDeviceBands();
    try {
      final eq = player.equalizer;
      await eq.setEnabled(eqEnabled);
      if (eqEnabled) {
        final bandLevels =
            eqPresetIndex >= 0 ? _eqPresetBands[eqPresetIndex] : eqBandLevels;
        final count = eqDeviceBandCount;
        final params = await eq.parameters;
        if (params.bands.length != count) {
          // The hardware bank differs from what we read at init (hot re-attach).
          await _readDeviceBands();
        }
        for (var b = 0; b < params.bands.length; b++) {
          final source = b < bandLevels.length ? bandLevels[b] : 0;
          await params.bands[b].setGain(source / 1000.0);
        }
      }
    } catch (_) {
      // Equalizer unavailable on this platform/device: settings persist.
    }
    try {
      await player.loudnessEnhancer.setEnabled(loudnessBoostLevel != 0);
      if (loudnessBoostLevel != 0) {
        // Native stored milliBels; the API takes decibels.
        await player.loudnessEnhancer
            .setTargetGain(loudnessBoostLevel / 1000.0);
      }
    } catch (_) {
      // LoudnessEnhancer unavailable: setting persists.
    }
  }

  Future<void> _readDeviceBands() async {
    try {
      final params = await player.equalizer.parameters;
      eqDeviceBandCount = params.bands.length;
      eqDeviceBandFrequencies =
          params.bands.map((b) => b.centerFrequency).toList();
    } catch (_) {
      // Keep the classic 5-band defaults.
    }
  }

  // ------------------------- FM -------------------------
  FmCapabilityInfo fmCapability = const FmCapabilityInfo([], false);

  // ------------------------- error surface -------------------------
  /// Last fatal init error, surfaced in the UI instead of a black screen.
  String initError = '';

  WebCatalog? _catalog;
  bool _initialized = false;

  void _scheduleInit() {
    Future(() async {
      try {
        await _init();
      } catch (e) {
        initError = 'Initialization problem: $e';
        notifyListeners();
      }
    });
  }

  Future<void> _init() async {
    if (_initialized) return;
    _initialized = true;

    activeSourceId = prefs.activeSourceId;
    resumeStation = prefs.readResumeStation();

    eqEnabled = prefs.eqEnabled;
    eqPresetIndex = prefs.eqPreset;
    eqBandLevels = prefs.eqBandLevels;
    bassBoostLevel = prefs.fxBass;
    stereoWidthLevel = prefs.fxWiden;
    loudnessBoostLevel = prefs.fxGainMb;

    try {
      nativeStations = await StationDatabase.all();
    } catch (e) {
      initError = 'Catalogue database problem: $e';
    }

    await _applyAudioEffects();
    _catalog = WebCatalog(onEvent: _onCatalogEvent);
    notifyListeners();
  }

  void _mergePlayerState(NowPlayingUiState playerState) {
    nowPlaying = playerState;
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Navigation
  // ---------------------------------------------------------------------

  void switchTab(AppTab next) {
    tab = next;
    if (next == AppTab.discover) {
      refreshDiscover();
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Catalog browsing
  // ---------------------------------------------------------------------

  Future<void> switchSource(String sourceId) async {
    if (sourceId == activeSourceId) return;
    activeSourceId = sourceId;
    await prefs.setActiveSource(sourceId);
    webStations = [];
    catalogQuery = '';
    await loadCatalog(activeSource.home);
    notifyListeners();
  }

  Future<void> loadCatalog(String url) async {
    final source = activeSource;
    final allowed =
        source.hosts + const ['onlineradiofm.in', 'www.onlineradiofm.in'];
    catalogUrl = url;
    catalogLoading = true;
    catalogStatus = '';
    resolvingStation = null;
    notifyListeners();
    try {
      await _catalog?.loadListing(source.id, url, allowed);
    } catch (e) {
      catalogLoading = false;
      catalogStatus = 'Could not load the directory page ($e).';
      notifyListeners();
    }
  }

  void _onCatalogEvent(CatalogEvent event) {
    switch (event) {
      case CatalogListing():
        catalogLoading = false;
        catalogTitle = event.pageTitle;
        if (event.stations.isEmpty) {
          catalogStatus =
              'No station cards found on this page. Try the reload button.';
        } else {
          webStations = event.stations;
          catalogStatus =
              '${event.stations.length} stations from the hidden browser.';
        }
        notifyListeners();
      case CatalogStreamReady():
        resolvingStation = null;
        resolvedStreamsByPageUrl[event.station.pageUrl] = event.streamUrls;
        resolvedStreamCandidates = event.streamUrls;
        resolvedStreamCandidateIndex = 0;
        _playResolved(event.station, event.streamUrls.first);
      case CatalogFailed():
        resolvingStation = null;
        catalogStatus = 'Stream resolution failed: ${event.reason}';
        nowPlaying = nowPlaying.copyWith(
          isResolving: false,
          streamFailed: true,
          errorDetail: event.reason,
        );
        notifyListeners();
    }
  }

  Future<void> playWebStation(WebStation station) async {
    if (OnlineRadioFmHost.isOnlineRadioFmUrl(station.pageUrl)) {
      // Website-owned playback: load the page in the hidden host.
      nowPlaying = nowPlaying.copyWith(
        mode: PlaybackMode.onlineRadioFm,
        stationTitle: station.title,
        artworkUrl: station.artworkUrl,
        stationUrl: station.pageUrl,
        isBuffering: true,
        isPlaying: false,
        streamFailed: false,
      );
      notifyListeners();
      await onlineRadioHost.open(station.pageUrl);
      nowPlaying = nowPlaying.copyWith(isBuffering: false);
      notifyListeners();
      return;
    }

    final cached = resolvedStreamsByPageUrl[station.pageUrl];
    if (cached != null && cached.isNotEmpty) {
      resolvedStreamCandidates = cached;
      resolvedStreamCandidateIndex = 0;
      await _playResolved(station, cached.first);
      return;
    }

    resolvingStation = station;
    nowPlaying = nowPlaying.copyWith(
      isResolving: true,
      resolvingTitle: station.title,
      streamFailed: false,
    );
    notifyListeners();
    final source = SourceRegistry.byId(station.sourceId);
    try {
      await _catalog?.resolveStation(
          station, source.hosts + const ['onlineradiofm.in']);
    } catch (e) {
      resolvingStation = null;
      catalogStatus = 'Stream resolution failed: $e';
      notifyListeners();
    }
  }

  Future<void> _playResolved(WebStation station, String streamUrl) async {
    final stationRow = Station(
      url: station.pageUrl,
      title: station.title,
      artworkUrl: station.artworkUrl,
      genre: 'directory-page:${station.sourceId}',
      resolvedStreamUrl: streamUrl,
    );
    await player.playStation(stationRow, overrideStreamUrl: streamUrl);
    nowPlaying = player.nowPlaying;

    // Cache into the catalogue so Favourites/Discover can play it later.
    try {
      await StationDatabase.upsert(stationRow.copyWith(lastPlayedAt: _nowMs()));
      nativeStations = await StationDatabase.all();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> retryLastStream() => player.retry();

  Future<void> togglePlayback() async {
    if (nowPlaying.mode == PlaybackMode.onlineRadioFm) {
      final muted = await onlineRadioHost.toggleMuted();
      nowPlaying = nowPlaying.copyWith(onlineRadioMuted: muted);
      notifyListeners();
      return;
    }
    await player.toggle();
  }

  Future<void> stopPlayback() async {
    await player.stop();
    await onlineRadioHost.dispose();
    nowPlaying = const NowPlayingUiState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Discover / Favourites
  // ---------------------------------------------------------------------

  String discoverQuery = '';
  String discoverRegion = '';
  String discoverLanguage = '';
  String discoverGenre = '';
  String discoverSort = 'title';

  List<Station> get discoverStations {
    var list = nativeStations.where((s) => s.resolvedStreamUrl.isNotEmpty || s.url.startsWith('http'));
    if (discoverQuery.isNotEmpty) {
      final q = discoverQuery.toLowerCase();
      list = list.where((s) =>
          s.title.toLowerCase().contains(q) ||
          s.region.toLowerCase().contains(q) ||
          s.language.toLowerCase().contains(q) ||
          s.genre.toLowerCase().contains(q));
    }
    if (discoverRegion.isNotEmpty) {
      list = list.where((s) => s.region == discoverRegion);
    }
    if (discoverLanguage.isNotEmpty) {
      list = list.where((s) => s.language == discoverLanguage);
    }
    if (discoverGenre.isNotEmpty) {
      list = list.where((s) => s.genre == discoverGenre);
    }
    final sorted = [...list];
    switch (discoverSort) {
      case 'title_desc':
        sorted.sort((a, b) => b.title.compareTo(a.title));
      case 'recent':
        sorted.sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
      default:
        sorted.sort((a, b) => a.title.compareTo(b.title));
    }
    return sorted;
  }

  void refreshDiscover() {
    // nativeStations is already live; nothing extra needed.
    notifyListeners();
  }

  Future<void> playNativeStation(Station station) async {
    final genre = station.genre;
    if (genre.startsWith('directory-page:') ||
        genre.startsWith('directory:')) {
      final sourceId =
          genre.replaceFirst(RegExp(r'^directory(-page)?:'), '');
      final cached = resolvedStreamsByPageUrl[station.url] ??
          (station.resolvedStreamUrl.isNotEmpty
              ? [station.resolvedStreamUrl]
              : null);
      if (cached != null && cached.isNotEmpty) {
        await player.playStation(station, overrideStreamUrl: cached.first);
      } else {
        await playWebStation(WebStation(
          station.title,
          station.url,
          station.artworkUrl,
          sourceId,
        ));
      }
    } else {
      await player.playStation(station);
    }
    nowPlaying = player.nowPlaying;
    await StationDatabase.upsert(station.copyWith(lastPlayedAt: _nowMs()));
    nativeStations = await StationDatabase.all();
    prefs.writeResumeStation(station);
    notifyListeners();
  }

  Future<void> toggleFavorite(Station station) async {
    final updated = station.copyWith(isFavorite: !station.isFavorite);
    await StationDatabase.upsert(updated);
    nativeStations = await StationDatabase.all();
    notifyListeners();
  }

  Future<void> removeFavorite(Station station) async {
    await StationDatabase.removeFavorite(station.url);
    await StationDatabase.deleteIfUnused(station.url);
    nativeStations = await StationDatabase.all();
    notifyListeners();
  }

  Future<void> deleteStation(Station station) async {
    await StationDatabase.delete(station.url);
    nativeStations = await StationDatabase.all();
    notifyListeners();
  }

  Future<void> addStream({
    required String title,
    required String url,
    String artworkUrl = '',
    String region = '',
    String language = '',
    String genre = '',
    bool saveFavorite = false,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      catalogStatus =
          'Invalid stream address. Use a complete HTTPS audio URL.';
      notifyListeners();
      return;
    }
    final station = Station(
      url: uri.toString(),
      title: title.trim().isNotEmpty ? title.trim() : uri.host,
      artworkUrl: artworkUrl,
      region: region,
      language: language,
      genre: genre,
      isFavorite: saveFavorite,
    );
    await StationDatabase.upsert(station);
    nativeStations = await StationDatabase.all();
    await playNativeStation(station);
  }

  Future<void> exportStations() async {
    final json = await StationTransfer.export(nativeStations);
    catalogStatus = json != null
        ? 'Export payload ready (${nativeStations.length} stations).'
        : 'Export cancelled.';
    notifyListeners();
  }

  Future<void> importStations() async {
    final imported = await StationTransfer.importFromFile();
    for (final s in imported) {
      await StationDatabase.upsert(s);
    }
    nativeStations = await StationDatabase.all();
    catalogStatus = 'Imported ${imported.length} stations.';
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Sleep timer + equalizer persistence
  // ---------------------------------------------------------------------

  void startSleepTimer(int minutes) {
    player.startSleepTimer(minutes);
    nowPlaying = player.nowPlaying;
    notifyListeners();
  }

  void cancelSleepTimer() {
    player.cancelSleepTimer();
    nowPlaying = player.nowPlaying;
    notifyListeners();
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    eqEnabled = enabled;
    await prefs.saveEq(
        enabled: enabled, preset: eqPresetIndex, bandLevels: eqBandLevels);
    await _applyAudioEffects();
    notifyListeners();
  }

  Future<void> setEqualizerPreset(int index) async {
    eqPresetIndex = index;
    eqBandLevels = [];
    await prefs.saveEq(
        enabled: eqEnabled, preset: index, bandLevels: eqBandLevels);
    await _applyAudioEffects();
    notifyListeners();
  }

  Future<void> setEqualizerBand(int band, int level) async {
    final levels = [...eqBandLevels];
    while (levels.length <= band) {
      levels.add(0);
    }
    levels[band] = level;
    eqBandLevels = levels;
    eqPresetIndex = -1;
    await prefs.saveEq(
        enabled: eqEnabled, preset: -1, bandLevels: levels);
    await _applyAudioEffects();
    notifyListeners();
  }

  Future<void> setBassBoost(int strength) async {
    bassBoostLevel = strength;
    await prefs.saveFx(
        bass: strength, widen: stereoWidthLevel, gainMb: loudnessBoostLevel);
    notifyListeners();
  }

  Future<void> setStereoWidth(int strength) async {
    stereoWidthLevel = strength;
    await prefs.saveFx(
        bass: bassBoostLevel, widen: strength, gainMb: loudnessBoostLevel);
    notifyListeners();
  }

  Future<void> setLoudnessBoost(int milliBels) async {
    loudnessBoostLevel = milliBels;
    await prefs.saveFx(
        bass: bassBoostLevel, widen: stereoWidthLevel, gainMb: milliBels);
    await _applyAudioEffects();
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // FM
  // ---------------------------------------------------------------------

  Future<void> refreshFmCapability() async {
    fmCapability = await FmCapability.detect();
    notifyListeners();
  }

  Future<void> openSystemFmApp() => FmCapability.openSystemFmApp();

  // ---------------------------------------------------------------------

  int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  @override
  void dispose() {
    _playerSubscription.cancel();
    _catalog?.dispose();
    onlineRadioHost.dispose();
    super.dispose();
  }
}
