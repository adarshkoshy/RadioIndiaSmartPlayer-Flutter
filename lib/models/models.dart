/// Data models for the Flutter port, mirroring the Kotlin app's contracts
/// (`PlayerContracts.kt`, `SourceRegistry.kt`, `WebCatalog.kt`,
/// `data/StationDatabase.kt`).

enum AppTab { listen, discover, regions, favourites, fmRadio }

enum PlaybackMode { none, nativeStream, onlineRadioFm }

/// A station row in the local catalogue (Room `native_stations`, schema v3).
class Station {
  const Station({
    required this.url,
    required this.title,
    this.artworkUrl = '',
    this.isFavorite = false,
    this.lastPlayedAt = 0,
    this.region = '',
    this.language = '',
    this.genre = '',
    this.resolvedStreamUrl = '',
  });

  final String url;
  final String title;
  final String artworkUrl;
  final bool isFavorite;
  final int lastPlayedAt;
  final String region;
  final String language;
  final String genre;
  final String resolvedStreamUrl;

  /// The part that actually plays: a cached resolved directory stream if
  /// present, otherwise the row's own URL.
  String get playableStreamUrl =>
      resolvedStreamUrl.trim().isNotEmpty ? resolvedStreamUrl.trim() : url;

  Station copyWith({
    String? url,
    String? title,
    String? artworkUrl,
    bool? isFavorite,
    int? lastPlayedAt,
    String? region,
    String? language,
    String? genre,
    String? resolvedStreamUrl,
  }) =>
      Station(
        url: url ?? this.url,
        title: title ?? this.title,
        artworkUrl: artworkUrl ?? this.artworkUrl,
        isFavorite: isFavorite ?? this.isFavorite,
        lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
        region: region ?? this.region,
        language: language ?? this.language,
        genre: genre ?? this.genre,
        resolvedStreamUrl: resolvedStreamUrl ?? this.resolvedStreamUrl,
      );

  Map<String, Object?> toMap() => {
        'url': url,
        'title': title,
        'artworkUrl': artworkUrl,
        'isFavorite': isFavorite ? 1 : 0,
        'lastPlayedAt': lastPlayedAt,
        'region': region,
        'language': language,
        'genre': genre,
        'resolvedStreamUrl': resolvedStreamUrl,
      };

  factory Station.fromMap(Map<String, Object?> map) => Station(
        url: map['url'] as String,
        title: map['title'] as String,
        artworkUrl: (map['artworkUrl'] as String?) ?? '',
        isFavorite: (map['isFavorite'] as int? ?? 0) == 1,
        lastPlayedAt: (map['lastPlayedAt'] as int? ?? 0),
        region: (map['region'] as String?) ?? '',
        language: (map['language'] as String?) ?? '',
        genre: (map['genre'] as String?) ?? '',
        resolvedStreamUrl: (map['resolvedStreamUrl'] as String?) ?? '',
      );
}

/// A directory source the hidden extractor may read
/// (port of `SourceRegistry.kt`'s `WebSource`).
class WebSource {
  const WebSource(this.id, this.label, this.home, this.hosts,
      {this.enabled = true, this.custom = false});

  final String id;
  final String label;
  final String home;
  final List<String> hosts;
  final bool enabled;
  final bool custom;

  bool hostsUrl(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase();
    if (host == null || host.isEmpty) return false;
    return hosts.any((h) => h.toLowerCase() == host);
  }
}

/// A station card harvested from a directory listing page
/// (port of `WebStation`).
class WebStation {
  const WebStation(this.title, this.pageUrl, this.artworkUrl, this.sourceId);

  final String title;
  final String pageUrl;
  final String artworkUrl;
  final String sourceId;
}

/// A region in the Regions tab (port of `RadioRegion`).
class RadioRegion {
  const RadioRegion(this.name, this.path, this.languages);

  final String name;
  final String path;
  final String languages;
}

/// Now Playing UI state (port of `NowPlayingUiState`).
class NowPlayingUiState {
  const NowPlayingUiState({
    this.mode = PlaybackMode.none,
    this.stationTitle = '',
    this.liveTrackTitle = '',
    this.artworkUrl = '',
    this.isPlaying = false,
    this.isBuffering = false,
    this.isResolving = false,
    this.resolvingTitle = '',
    this.streamFailed = false,
    this.onlineRadioMuted = false,
    this.streamInfo,
    this.sleepTimerActive = false,
    this.playbackMessage = '',
    this.stationUrl = '',
    this.errorDetail = '',
    this.canSkipFavorites = false,
  });

  final PlaybackMode mode;
  final String stationTitle;
  final String liveTrackTitle;
  final String artworkUrl;
  final bool isPlaying;
  final bool isBuffering;
  final bool isResolving;
  final String resolvingTitle;
  final bool streamFailed;
  final bool onlineRadioMuted;
  final String? streamInfo;
  final bool sleepTimerActive;
  final String playbackMessage;
  final String stationUrl;
  final String errorDetail;
  final bool canSkipFavorites;

  String get displayTitle {
    if (isResolving && resolvingTitle.isNotEmpty) return resolvingTitle;
    if (stationTitle.isNotEmpty) return stationTitle;
    return '';
  }

  bool get isVisible =>
      displayTitle.isNotEmpty || mode != PlaybackMode.none;

  NowPlayingUiState copyWith({
    PlaybackMode? mode,
    String? stationTitle,
    String? liveTrackTitle,
    String? artworkUrl,
    bool? isPlaying,
    bool? isBuffering,
    bool? isResolving,
    String? resolvingTitle,
    bool? streamFailed,
    bool? onlineRadioMuted,
    String? streamInfo,
    bool? sleepTimerActive,
    String? playbackMessage,
    String? stationUrl,
    String? errorDetail,
    bool? canSkipFavorites,
  }) =>
      NowPlayingUiState(
        mode: mode ?? this.mode,
        stationTitle: stationTitle ?? this.stationTitle,
        liveTrackTitle: liveTrackTitle ?? this.liveTrackTitle,
        artworkUrl: artworkUrl ?? this.artworkUrl,
        isPlaying: isPlaying ?? this.isPlaying,
        isBuffering: isBuffering ?? this.isBuffering,
        isResolving: isResolving ?? this.isResolving,
        resolvingTitle: resolvingTitle ?? this.resolvingTitle,
        streamFailed: streamFailed ?? this.streamFailed,
        onlineRadioMuted: onlineRadioMuted ?? this.onlineRadioMuted,
        streamInfo: streamInfo ?? this.streamInfo,
        sleepTimerActive: sleepTimerActive ?? this.sleepTimerActive,
        playbackMessage: playbackMessage ?? this.playbackMessage,
        stationUrl: stationUrl ?? this.stationUrl,
        errorDetail: errorDetail ?? this.errorDetail,
        canSkipFavorites: canSkipFavorites ?? this.canSkipFavorites,
      );
}

/// Equalizer snapshot for the Tune sheet.
class EqualizerSnapshot {
  const EqualizerSnapshot({
    this.enabled = false,
    this.bandCount = 5,
    this.levelRange = const [-1500, 1500],
    this.bandFrequencies = const [60000, 230000, 910000, 3600000, 13000000],
    this.presetNames = const ['Normal', 'Classical', 'Dance', 'Flat'],
    this.presetIndex = -1,
    this.bandLevels = const [0, 0, 0, 0, 0],
    this.bassBoost = 0,
    this.stereoWidth = 0,
    this.loudnessMilliBels = 0,
  });

  final bool enabled;
  final int bandCount;
  final List<int> levelRange;
  final List<int> bandFrequencies;
  final List<String> presetNames;
  final int presetIndex;
  final List<int> bandLevels;
  final int bassBoost;
  final int stereoWidth;
  final int loudnessMilliBels;
}
