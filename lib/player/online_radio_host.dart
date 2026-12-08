import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Port of `OnlineRadioPlayerScreen.kt`: keeps an OnlineRadioFM.in station
/// page loaded in a hidden, headless WebView. The page owns its playback; no
/// stream URLs are extracted. Top-level navigation is restricted to
/// OnlineRadioFM so links cannot launch an external browser. The transport
/// button mutes/unmutes accessible website audio rather than pausing the
/// site player, and media events exposed by the top-level page are reflected
/// best-effort (cross-origin embedded frames stay isolated by the browser).
class OnlineRadioFmHost {
  OnlineRadioFmHost({this.onTitleChanged, this.onPlaybackStateChanged});

  /// Receives 'playing' | 'paused' | 'buffering' | 'error' from the page's
  /// own media elements.
  final void Function(String title)? onTitleChanged;
  final void Function(String state)? onPlaybackStateChanged;

  HeadlessInAppWebView? _view;
  bool _muted = false;
  InAppWebViewController? _controller;

  static bool isOnlineRadioFmUrl(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    return host == 'onlineradiofm.in' || host == 'www.onlineradiofm.in';
  }

  /// Loads the station page (silently) and installs the media observer.
  Future<void> open(String pageUrl) async {
    await _ensureView();
    await _controller?.loadUrl(
        urlRequest: URLRequest(url: WebUri(pageUrl)));
  }

  Future<void> _ensureView() async {
    if (_view != null) return;
    _view = HeadlessInAppWebView(
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        transparentBackground: true,
        mediaPlaybackRequiresUserGesture: false,
        supportZoom: false,
      ),
      initialUrlRequest: URLRequest(url: WebUri('about:blank')),
      onWebViewCreated: (controller) {
        _controller = controller;
        controller.addJavaScriptHandler(
          handlerName: 'fmMediaEvent',
          callback: (args) {
            if (args.isNotEmpty && args.first is String) {
              onPlaybackStateChanged?.call(args.first as String);
            }
            return null;
          },
        );
      },
      shouldOverrideUrlLoading: (controller, action) async {
        // Top-level navigation outside OnlineRadioFM is blocked instead of
        // launching an external browser.
        final url = action.request.url.toString();
        final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
        final allowed = host == 'onlineradiofm.in' ||
            host == 'www.onlineradiofm.in';
        return allowed
            ? NavigationActionPolicy.ALLOW
            : NavigationActionPolicy.CANCEL;
      },
      onLoadStop: (controller, url) {
        controller.evaluateJavascript(source: _mediaObserverScript(_muted));
      },
      onTitleChanged: (controller, title) {
        if (title != null && title.isNotEmpty) onTitleChanged?.call(title);
      },
    );
    await _view!.run();
  }

  /// Toggles muting of the page's accessible audio elements. Returns the
  /// new muted state.
  Future<bool> toggleMuted() async {
    _muted = !_muted;
    await _controller?.evaluateJavascript(
        source: 'window.__radioIndiaMuted = $_muted;');
    return _muted;
  }

  String _mediaObserverScript(bool muted) => '''
(function(){
  window.__radioIndiaMuted=$muted;
  try{
    var auds=document.querySelectorAll('audio,video');
    for(var i=0;i<auds.length;i++){
      try{auds[i].muted=window.__radioIndiaMuted}catch(e){}
    }
    document.addEventListener('play',function(e){
      try{window.flutter_inappwebview.callHandler('fmMediaEvent','playing')}catch(e){}
    },true);
    document.addEventListener('pause',function(e){
      try{window.flutter_inappwebview.callHandler('fmMediaEvent','paused')}catch(e){}
    },true);
    document.addEventListener('playing',function(e){
      try{window.flutter_inappwebview.callHandler('fmMediaEvent','playing')}catch(e){}
    },true);
    document.addEventListener('error',function(e){
      try{window.flutter_inappwebview.callHandler('fmMediaEvent','error')}catch(e){}
    },true);
  }catch(e){}
})();
''';

  Future<void> dispose() async {
    await _view?.dispose();
    _view = null;
  }
}
