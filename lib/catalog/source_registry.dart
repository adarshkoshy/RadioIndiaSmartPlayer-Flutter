import '../models/models.dart';

/// Port of `SourceRegistry.kt`: the built-in directory sources plus custom
/// HTTPS sources the user adds. Region paths (`/radio/kerala`, …) map onto
/// each source's home URL.
class SourceRegistry {
  const SourceRegistry._();

  static const builtIns = <WebSource>[
    WebSource('radioindia', 'RadioIndia.in', 'https://www.radioindia.in',
        ['www.radioindia.in', 'radioindia.in']),
    WebSource('radiosindia', 'RadiosIndia.com', 'https://radiosindia.com',
        ['radiosindia.com', 'www.radiosindia.com']),
    WebSource('onlineradiofm', 'OnlineRadioFM.in',
        'https://onlineradiofm.in/stations',
        ['onlineradiofm.in', 'www.onlineradiofm.in']),
  ];

  static String displayLabel(String sourceId) {
    for (final s in builtIns) {
      if (s.id == sourceId) return s.label;
    }
    return sourceId;
  }

  static WebSource byId(String id) =>
      builtIns.firstWhere((s) => s.id == id, orElse: () => builtIns.first);
}
