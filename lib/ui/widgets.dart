import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Shared station-card artwork: the station's own HTTPS artwork with a
/// radio-line-art placeholder fallback.
class StationArtwork extends StatelessWidget {
  const StationArtwork({
    super.key,
    required this.url,
    required this.title,
    this.size = 56,
    this.borderRadius = 14,
  });

  final String url;
  final String title;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url);
    final https = url.isNotEmpty &&
        uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty;
    final radius = BorderRadius.circular(borderRadius);
    if (!https) {
      return _placeholder(radius);
    }
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: size,
        height: size,
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (context, url) => _placeholderBody(),
          errorWidget: (context, url, error) => _placeholderBody(),
        ),
      ),
    );
  }

  Widget _placeholder(BorderRadius radius) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: const Color(0xFF2A2118),
        ),
        child: Icon(Icons.radio, color: Colors.amberAccent, size: size * 0.45),
      );

  Widget _placeholderBody() => Container(
        color: const Color(0xFF2A2118),
        child: Icon(Icons.radio, color: Colors.amberAccent, size: size * 0.45),
      );
}
