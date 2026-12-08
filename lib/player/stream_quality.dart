import 'package:http/http.dart' as http;

/// Best-effort live stream-quality readout (the "LIVE RADIO • AAC • 44.1 kHz
/// • 128 kbps • stereo" line). The Kotlin app reads codec/sample rate/
/// channels from Media3's decoded Format; this port derives what it can
/// from the stream's HTTP response headers (Content-Type, ICY bitrate
/// hints), which is what the directory streams advertise.
class StreamQuality {
  const StreamQuality._();

  static Future<String?> probe(String url) async {
    try {
      http.Response? response;
      try {
        response = await http
            .head(Uri.parse(url))
            .timeout(const Duration(seconds: 6));
      } catch (_) {
        response = await http
            .get(Uri.parse(url), headers: {'Range': 'bytes=0-0'})
            .timeout(const Duration(seconds: 6));
      }
      if (response.statusCode >= 400) return null;

      final headers = response.headers;
      final parts = <String>[];

      final contentType =
          (headers['content-type'] ?? headers['Content-Type'] ?? '').trim();
      if (contentType.isNotEmpty) {
        if (contentType.contains('mpegurl') || contentType.contains('m3u8')) {
          parts.add('HLS');
        } else if (contentType.contains('mpeg') ||
            contentType.contains('mp3')) {
          parts.add('MP3');
        } else if (contentType.contains('aac')) {
          parts.add('AAC');
        } else if (contentType.contains('ogg')) {
          parts.add('OGG');
        }
      }

      final icyBr = (headers['icy-br'] ?? headers['Icy-Br'] ?? '').trim();
      if (icyBr.isNotEmpty) {
        final br = int.tryParse(icyBr);
        if (br != null && br > 0) parts.add('$br kbps');
      }

      final icyName =
          (headers['icy-name'] ?? headers['Icy-Name'] ?? '').trim();
      final icyAudioInfo =
          (headers['icy-audio-info'] ?? headers['Icy-Audio-Info'] ?? '').trim();
      if (icyAudioInfo.isNotEmpty) {
        // e.g. "ice-samplerate=44100;ice-bitrate=128;ice-channels=2"
        final map = <String, String>{};
        icyAudioInfo.split(';').forEach((pair) {
          final kv = pair.split('=');
          if (kv.length == 2) map[kv[0].trim()] = kv[1].trim();
        });
        final sr = map['ice-samplerate'] ?? map['samplerate'];
        final ch = map['ice-channels'] ?? map['channels'];
        if (sr != null && sr.length >= 5) {
          parts.add('${(int.tryParse(sr) ?? 0) ~/ 1000} kHz');
        }
        if (ch == '2') {
          parts.add('stereo');
        } else if (ch == '1') {
          parts.add('mono');
        }
      }

      if (parts.isEmpty && icyName.isNotEmpty) return 'LIVE • $icyName';
      if (parts.isEmpty) return 'LIVE RADIO';
      return 'LIVE • ${parts.join(' • ')}';
    } catch (_) {
      return null;
    }
  }
}
