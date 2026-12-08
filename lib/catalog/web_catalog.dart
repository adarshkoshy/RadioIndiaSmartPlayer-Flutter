import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../models/models.dart';
import 'web_catalog_parser.dart';

/// Events reported by the hidden extraction engine (port of `CatalogEvent`).
sealed class CatalogEvent {
  const CatalogEvent();
}

class CatalogListing extends CatalogEvent {
  const CatalogListing(this.stations, this.pageTitle, this.url);

  final List<WebStation> stations;
  final String pageTitle;
  final String url;
}

class CatalogStreamReady extends CatalogEvent {
  const CatalogStreamReady(this.station, this.streamUrls);

  final WebStation station;
  final List<String> streamUrls;
}

class CatalogFailed extends CatalogEvent {
  const CatalogFailed(this.url, this.reason);

  final String url;
  final String reason;
}

/// The hidden, headless WebView that reads directory listing pages and
/// station pages (port of `WebCatalog.kt`). It is an invisible data reader:
/// it never renders anything on screen, plays no audio itself and shows no
/// ads. The Flutter widgets render its output.
///
/// This port drives the extraction through `flutter_inappwebview`'s
/// JavaScript handlers; the injected scripts and the AES-CFB decryption are
/// ports of the Kotlin originals.
class WebCatalog {
  WebCatalog({required this.onEvent});

  final void Function(CatalogEvent) onEvent;

  InAppWebViewController? _controller;
  HeadlessInAppWebView? _view;
  String _sourceId = '';
  String? _activeListingUrl;
  WebStation? _pendingStation;

  bool _isHttpUrl(String? url) =>
      url != null &&
      url.isNotEmpty &&
      !url.toLowerCase().startsWith('about:blank') &&
      (url.toLowerCase().startsWith('http://') ||
          url.toLowerCase().startsWith('https://'));

  /// Loads a listing page for extraction.
  Future<void> loadListing(
      String sourceId, String url, List<String> allowedHosts) async {
    _sourceId = sourceId;
    _pendingStation = null;
    _activeListingUrl = url;
    await _ensureView(allowedHosts);
    await _controller?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  /// Loads a station page to resolve its embedded stream list.
  Future<void> resolveStation(
      WebStation station, List<String> allowedHosts) async {
    _sourceId = station.sourceId;
    _pendingStation = station;
    _activeListingUrl = null;
    await _ensureView(allowedHosts);
    await _controller
        ?.loadUrl(urlRequest: URLRequest(url: WebUri(station.pageUrl)));
  }

  Future<void> _ensureView(List<String> allowedHosts) async {
    if (_view != null && _controller != null) return;
    _view = HeadlessInAppWebView(
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        transparentBackground: true,
        supportZoom: false,
        disableContextMenu: true,
        mediaPlaybackRequiresUserGesture: true,
      ),
      initialUrlRequest: URLRequest(url: WebUri('about:blank')),
      onWebViewCreated: (controller) {
        _controller = controller;
        controller.addJavaScriptHandler(
          handlerName: 'catalogListing',
          callback: (args) {
            if (args.isEmpty || args.first is! String) return null;
            try {
              final data = jsonDecodeOf(args.first as String);
              if (data != null) handleListingMessage(data);
            } catch (_) {}
            return null;
          },
        );
        controller.addJavaScriptHandler(
          handlerName: 'catalogStation',
          callback: (args) {
            if (args.isEmpty || args.first is! String) return null;
            try {
              final data = jsonDecodeOf(args.first as String);
              if (data != null) handleStationMessage(data);
            } catch (_) {}
            return null;
          },
        );
      },
      onLoadStop: (controller, url) {
        final u = url?.toString() ?? '';
        if (!_isHttpUrl(u)) return;
        final station = _pendingStation;
        if (station != null && _sameUrl(u, station.pageUrl)) {
          controller.evaluateJavascript(
              source: WebCatalogParser.buildStationScript(_now()));
        } else if (_activeListingUrl != null &&
            _sameUrl(u, _activeListingUrl!)) {
          controller.evaluateJavascript(
              source: WebCatalogParser.buildListingScript(
                  _now(), _sourceId));
        }
      },
      onLoadError: (controller, url, code, message) {
        final u = url?.toString() ?? '';
        if (!_isHttpUrl(u)) return;
        if (message.contains('ERR_ABORTED')) return;
        final station = _pendingStation;
        if (station != null && _sameUrl(u, station.pageUrl)) {
          _pendingStation = null;
          onEvent(CatalogFailed(u, 'Page failed to load: $message'));
        }
      },
      onConsoleMessage: (controller, message) {
        if (kDebugMode) debugPrint('[webcatalog] ${message.message}');
      },
    );
    await _view!.run();
  }

  /// Feeds a `catalogListing` handler payload back to the engine.
  void handleListingMessage(Map<dynamic, dynamic> data) {
    final stations = WebCatalogParser.parseListing(
        (data['stations'] as List? ?? const []).cast<dynamic>());
    _pendingStation = null;
    onEvent(CatalogListing(stations, (data['pageTitle'] ?? '') as String,
        (data['url'] ?? '') as String));
  }

  /// Feeds a `catalogStation` handler payload back and performs the
  /// AES-CFB decryption + stream extraction.
  void handleStationMessage(Map<dynamic, dynamic> data) {
    final station = _pendingStation;
    if (station == null) return;
    _pendingStation = null;

    final lastUpdate = (data['lastUpdate'] ?? '') as String;
    final encrypted = (data['encryptedStreams'] ?? '') as String;
    if (encrypted.isEmpty) {
      onEvent(CatalogFailed(station.pageUrl,
          'No embedded stream list found on the station page.'));
      return;
    }
    final plaintext = WebCatalogParser.decryptStreams(encrypted, lastUpdate);
    final urls = plaintext == null
        ? const <String>[]
        : WebCatalogParser.extractStreamUrls(plaintext);
    if (urls.isEmpty) {
      onEvent(CatalogFailed(station.pageUrl,
          'Could not decrypt the embedded stream list.'));
      return;
    }
    onEvent(CatalogStreamReady(station, urls));
  }

  bool _sameUrl(String a, String b) =>
      a.split('#')[0] == b.split('#')[0];

  int _now() => DateTime.now().microsecondsSinceEpoch;

  Future<void> dispose() async {
    await _view?.dispose();
    _view = null;
    _controller = null;
  }
}

Map<dynamic, dynamic>? jsonDecodeOf(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) return decoded.cast<dynamic, dynamic>();
    return null;
  } catch (_) {
    return null;
  }
}
