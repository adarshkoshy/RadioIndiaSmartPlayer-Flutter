import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/api.dart' as pc;
import 'package:pointycastle/block/modes/cfb.dart';
import 'package:pointycastle/block/aes_fast.dart' show AESFastEngine;

import '../models/models.dart';

/// Pure-Dart mirror of `WebCatalog.kt`'s extraction logic: the listing/station
/// scripts are injected into the hidden WebView; the results come back as
/// JSON through the JavaScript handler and are parsed here.
///
/// The station-page stream list is AES-256-CFB encrypted exactly like the
/// sites' own web player: the key is derived by cyclically repeating the
/// page's `#last-update` timestamp to 32 bytes, the IV is the first 16 bytes
/// of the payload. (Verified against the live sites.)
class WebCatalogParser {
  const WebCatalogParser._();

  /// Builds the listing-harvest script (port of `buildListingScript`).
  static String buildListingScript(int requestId, String sourceId) => '''
(function(){
  var reqId=$requestId,sent=false,collected={};
  var baseUrl=document.baseURI||location.href;
  var pageUrl=location.href.split('#')[0];
  function txt(e){return (e&&e.textContent||'').replace(/\\s+/g,' ').trim()}
  function abs(h){try{return new URL(h,baseUrl).href.split('#')[0]}catch(e){return ''}}
  function isPlaceholder(u){if(!u)return true;if(/^data:image\\//i.test(u))return true;return /\\/load\\.gif(\\?|#|\$)/i.test(u)||/placeholder/i.test(u);}
  function pickArt(img){if(!img)return '';var attrs=['data-src','data-lazy-src','data-original','src'];for(var k=0;k<attrs.length;k++){var raw=img.getAttribute(attrs[k])||'';if(!raw)continue;var u=abs(raw);if(u&&!isPlaceholder(u))return u;}return '';}
  var excluded=/^(home|hindi|tamil|malayalam|kannada|punjabi|english|bollywood|akashvani|more radios|more tamil|more air radios|show more|load more|image|about us|help|contact us|all regions|kerala|karnataka|maharashtra|tamil nadu|andhra pradesh|west bengal|delhi)\$/i;
  function collect(){
    var byUrl={},host=(location.hostname||'').toLowerCase();
    var isOnlineRadioFm=/(^|\\.)onlineradiofm\\.in\$/.test(host);
    var links=isOnlineRadioFm?document.querySelectorAll('ul.stations a[href], .stations a[href]'):document.querySelectorAll('a[href]');
    if(isOnlineRadioFm&&(!links||links.length===0))links=document.querySelectorAll('a[href]');
    for(var i=0;i<links.length;i++){
      var a=links[i],u=abs(a.getAttribute('href')||'');
      if(!u||u===pageUrl)continue;
      var p;try{p=new URL(u)}catch(e){continue}
      if(p.origin!==location.origin)continue;
      var t=txt(a);
      if(!t||excluded.test(t))continue;
      var img=a.querySelector?a.querySelector('img'):null;
      byUrl[u]={title:t,pageUrl:u,artworkUrl:pickArt(img),sourceId:'+JSON.stringify(sourceId)+'};
    }
    var stations=Object.keys(byUrl).map(function(k){return byUrl[k]});
    if(!sent){sent=true;
      try{window.flutter_inappwebview.callHandler('catalogListing',JSON.stringify({reqId:reqId,url:pageUrl,pageTitle:document.title||'',stations:stations}))}catch(e){}
    }
  }
  if(document.readyState==='complete'||document.readyState==='interactive'){setTimeout(collect,400)}
  else{document.addEventListener('DOMContentLoaded',function(){setTimeout(collect,400)});}
  setTimeout(function(){if(!sent){sent=true;try{window.flutter_inappwebview.callHandler('catalogListing',JSON.stringify({reqId:reqId,url:pageUrl,pageTitle:document.title||'',stations:[]}))}catch(e){}}},11000);
})();
''';

  /// Builds the station-page script (port of `buildStationScript`): pulls the
  /// embedded stream list plus the `#last-update` timestamp used as the key.
  static String buildStationScript(int requestId) => '''
(function(){
  var reqId=$requestId,sent=false;
  function report(data){if(sent)return;sent=true;try{window.flutter_inappwebview.callHandler('catalogStation',JSON.stringify(data))}catch(e){}}
  setTimeout(function(){
    var lastUpdate='';
    var el=document.getElementById('last-update');
    if(el){lastUpdate=(el.textContent||'').replace(/\\s+/g,' ').trim()}
    var enc='';
    var streamsEl=document.getElementById('radio-streams-json');
    if(streamsEl){enc=(streamsEl.textContent||'').replace(/\\s+/g,'').trim()}
    report({reqId:reqId,url:location.href.split('#')[0],title:document.title||'',lastUpdate:lastUpdate,encryptedStreams:enc});
  },900);
  setTimeout(function(){report({reqId:reqId,url:location.href.split('#')[0],title:document.title||'',lastUpdate:'',encryptedStreams:''})},11000);
})();
''';

  /// Parses a listing payload from the WebView into [WebStation] rows.
  static List<WebStation> parseListing(List<dynamic> raw) => raw
      .map((e) => e is Map ? e : null)
      .whereType<Map>()
      .map((m) => WebStation(
            ((m['title'] ?? '') as String).trim(),
            ((m['pageUrl'] ?? '') as String).trim(),
            ((m['artworkUrl'] ?? '') as String).trim(),
            ((m['sourceId'] ?? '') as String).trim(),
          ))
      .where((s) => s.title.isNotEmpty && s.pageUrl.isNotEmpty)
      .toList();

  /// Decrypts the embedded stream list (AES-256-CFB, key derived from the
  /// page's `#last-update` timestamp repeated to 32 bytes, IV = first 16
  /// bytes of the payload). Returns the plaintext stream-list JSON.
  static String? decryptStreams(String base64Payload, String lastUpdate) {
    if (base64Payload.isEmpty || lastUpdate.isEmpty) return null;
    try {
      final bytes = base64Decode(base64Payload);
      if (bytes.length <= 16) return null;
      final iv = Uint8List.sublistView(bytes, 0, 16);
      final cipherBytes = Uint8List.sublistView(bytes, 16);

      // Key: timestamp characters cyclically repeated to 32 bytes.
      final ts = utf8.encode(lastUpdate);
      final key = Uint8List.fromList(
          List<int>.generate(32, (i) => ts[i % ts.length]));

      final cfb = CFBBlockCipher(AESFastEngine(), 16)
        ..init(
          false, // decrypt
          pc.ParametersWithIV(pc.KeyParameter(key), iv),
        );
      final out = cfb.process(cipherBytes);
      return utf8.decode(out, allowMalformed: true).trim();
    } catch (_) {
      return null;
    }
  }

  /// Extracts the playable stream URLs from the decrypted plaintext.
  static List<String> extractStreamUrls(String plaintext) {
    if (plaintext.isEmpty) return const [];
    try {
      final decoded = jsonDecode(plaintext);
      final urls = <String>[];
      void walk(Object? node) {
        if (node is String) {
          final t = node.trim();
          if ((t.startsWith('http://') || t.startsWith('https://')) &&
              (t.endsWith('.mp3') ||
                  t.endsWith('.m3u8') ||
                  t.endsWith('.aac') ||
                  t.contains('/stream') ||
                  t.contains(':8000') ||
                  t.contains('/live'))) {
            urls.add(t);
          }
        } else if (node is List) {
          node.forEach(walk);
        } else if (node is Map) {
          node.values.forEach(walk);
        }
      }

      walk(decoded);
      return urls.toSet().toList();
    } catch (_) {
      // Payload may be a bare comma/pipe separated list rather than JSON.
      return plaintext
          .split(RegExp(r'[,|]'))
          .map((s) => s.trim())
          .where((s) =>
              s.startsWith('http://') || s.startsWith('https://'))
          .toSet()
          .toList();
    }
  }
}
