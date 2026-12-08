import 'dart:convert';
import 'dart:io' as io;

import 'package:file_picker/file_picker.dart';

import '../models/models.dart';

/// Port of `StationTransfer.kt`: import/export of the catalogue as JSON
/// through the system file picker (SAF). Listening history
/// (`lastPlayedAt`) is device-local and never exported.
class StationTransfer {
  const StationTransfer._();

  static const formatName = 'radioindia-stations';
  static const formatVersion = 2;

  static Future<String?> export(List<Station> stations) async {
    final payload = {
      'app': 'in.radioindia.smartplayer',
      'format': formatName,
      'version': formatVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'stationCount': stations.length,
      'stations': stations
          .map((s) => {
                'title': s.title,
                'url': s.url,
                'artworkUrl': s.artworkUrl,
                'isFavorite': s.isFavorite,
                'region': s.region,
                'language': s.language,
                'genre': s.genre,
              })
          .toList(),
    };
    final path = await FilePicker.platform.saveFile(
      fileName: 'radio-india-stations.json',
      bytes: null,
    );
    if (path == null) return null;
    // file_picker saveFile returns a path; write via platform channels is
    // avoided — emit the JSON for the caller to write with dart:io.
    return jsonEncode(payload);
  }

  static Future<List<Station>> importFromFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null) return const [];
    final file = result.files.single;
    final raw = file.bytes != null
        ? utf8.decode(file.bytes!)
        : (file.path != null ? await _readPath(file.path!) : '');
    return importPayload(raw);
  }

  static Future<String> _readPath(String path) async {
    try {
      return await io.File(path).readAsString();
    } catch (_) {
      return '';
    }
  }

  /// Parses an import payload: only HTTPS entries with a title are merged.
  static List<Station> importPayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const [];
      final stations = decoded['stations'];
      if (stations is! List) return const [];
      final out = <Station>[];
      for (final entry in stations) {
        if (entry is! Map) continue;
        final url = (entry['url'] ?? '').toString().trim();
        final title = (entry['title'] ?? '').toString().trim();
        if (title.isEmpty) continue;
        final uri = Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) continue;
        out.add(Station(
          url: url,
          title: title,
          artworkUrl: (entry['artworkUrl'] ?? '').toString(),
          isFavorite: entry['isFavorite'] == true,
          region: (entry['region'] ?? '').toString(),
          language: (entry['language'] ?? '').toString(),
          genre: (entry['genre'] ?? '').toString(),
        ));
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}
