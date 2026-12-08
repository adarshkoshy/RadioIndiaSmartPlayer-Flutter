import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Preference keys mirrored from the Kotlin app (SharedPreferences
/// `radioindia_player`): active source, last station, equalizer and sound
/// boost settings, sleep timer.
class AppPrefs {
  static const keyActiveSource = 'active_source';
  static const keySelectedSource = 'selected_directory_source';
  static const keyLastStationTitle = 'last_station_title';
  static const keyLastStationUrl = 'last_station_url';
  static const keyLastStationArtwork = 'last_station_artwork';
  static const keyLastStationRegion = 'last_station_region';
  static const keyLastStationLanguage = 'last_station_language';
  static const keyLastStationGenre = 'last_station_genre';
  static const keyEqEnabled = 'eq_enabled';
  static const keyEqPreset = 'eq_preset';
  static const keyEqBandPrefix = 'eq_band_';
  static const keyFxBass = 'fx_bass';
  static const keyFxWiden = 'fx_widen';
  static const keyFxGainMb = 'fx_gain_mb';

  final SharedPreferences _prefs;
  AppPrefs(this._prefs);

  String get activeSourceId =>
      _prefs.getString(keyActiveSource) ??
      _prefs.getString(keySelectedSource) ??
      'radioindia';

  Future<void> setActiveSource(String id) async {
    await _prefs.setString(keyActiveSource, id);
    await _prefs.setString(keySelectedSource, id);
  }

  Station? readResumeStation() {
    final url = _prefs.getString(keyLastStationUrl);
    if (url == null || url.trim().isEmpty) return null;
    return Station(
      url: url,
      title: _prefs.getString(keyLastStationTitle) ?? 'Live Radio',
      artworkUrl: _prefs.getString(keyLastStationArtwork) ?? '',
      region: _prefs.getString(keyLastStationRegion) ?? '',
      language: _prefs.getString(keyLastStationLanguage) ?? '',
      genre: _prefs.getString(keyLastStationGenre) ?? '',
    );
  }

  Future<void> writeResumeStation(Station station) async {
    await _prefs.setString(keyLastStationTitle, station.title);
    await _prefs.setString(keyLastStationUrl, station.url);
    await _prefs.setString(keyLastStationArtwork, station.artworkUrl);
    await _prefs.setString(keyLastStationRegion, station.region);
    await _prefs.setString(keyLastStationLanguage, station.language);
    await _prefs.setString(keyLastStationGenre, station.genre);
  }

  bool get eqEnabled => _prefs.getBool(keyEqEnabled) ?? false;

  int get eqPreset => _prefs.getInt(keyEqPreset) ?? -1;

  List<int> get eqBandLevels {
    final raw = _prefs.getString('${keyEqBandPrefix}list');
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        return list.map((e) => e as int).toList();
      } catch (_) {}
    }
    return const [];
  }

  Future<void> saveEq({
    required bool enabled,
    required int preset,
    required List<int> bandLevels,
  }) async {
    await _prefs.setBool(keyEqEnabled, enabled);
    await _prefs.setInt(keyEqPreset, preset);
    await _prefs.setString(
        '${keyEqBandPrefix}list', jsonEncode(bandLevels));
  }

  int get fxBass => _prefs.getInt(keyFxBass) ?? 0;
  int get fxWiden => _prefs.getInt(keyFxWiden) ?? 0;
  int get fxGainMb => _prefs.getInt(keyFxGainMb) ?? 0;

  Future<void> saveFx({
    required int bass,
    required int widen,
    required int gainMb,
  }) async {
    await _prefs.setInt(keyFxBass, bass);
    await _prefs.setInt(keyFxWiden, widen);
    await _prefs.setInt(keyFxGainMb, gainMb);
  }
}
