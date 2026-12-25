import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/download_models.dart';

class SniffedResource {
  SniffedResource({
    required this.url,
    required this.title,
    required this.category,
    this.mimeType,
    this.qualityLabel,
    this.sizeBytes,
    this.sourcePageUrl,
    DateTime? detectedAt,
  }) : detectedAt = detectedAt ?? DateTime.now();

  final String url;
  final String title;
  final FileCategory category;
  final String? mimeType;
  final String? qualityLabel;
  final int? sizeBytes;
  final String? sourcePageUrl;
  final DateTime detectedAt;

  bool get isStream =>
      url.toLowerCase().contains('.m3u8') ||
      url.toLowerCase().contains('.mpd');
}

/// Real-time media, stream (HLS/DASH/MP4/MP3), and downloadable link sniffer
/// for both the integrated WebView browser and standalone URL page grabbing.
class MediaSniffer extends ChangeNotifier {
  final List<SniffedResource> _resources = [];
  final Set<String> _seenUrls = {};

  List<SniffedResource> get resources => List.unmodifiable(_resources);

  int get count => _resources.length;

  void clear() {
    _resources.clear();
    _seenUrls.clear();
    notifyListeners();
  }

  void recordCandidate({
    required String url,
    String? title,
    String? mimeType,
    String? qualityLabel,
    int? sizeBytes,
    String? sourcePageUrl,
  }) {
    final clean = url.trim();
    if (clean.isEmpty || clean.startsWith('data:') || clean.startsWith('blob:')) {
      return;
    }
    if (!_seenUrls.add(clean)) return;

    final derivedName = (title != null && title.trim().isNotEmpty)
        ? title.trim()
        : deriveFileName(clean);
    final category = FileCategoryExt.detect(clean, mimeType: mimeType);

    _resources.insert(
      0,
      SniffedResource(
        url: clean,
        title: derivedName,
        category: category,
        mimeType: mimeType,
        qualityLabel: qualityLabel ?? _inferQuality(clean),
        sizeBytes: sizeBytes,
        sourcePageUrl: sourcePageUrl,
      ),
    );
    notifyListeners();
  }

  /// Extracts media, streams, documents, archives, apps, and magnet links from raw HTML.
  List<SniffedResource> sniffFromHtml(String html, {required String baseUrl}) {
    final baseUri = Uri.tryParse(baseUrl);
    final found = <SniffedResource>[];
    final seenLocal = <String>{};

    final attrRegex = RegExp(
      r'''(?:href|src|data-src|content)\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    );

    final magnetRegex = RegExp(
      r'''magnet:\?xt=urn:btih:[a-zA-Z0-9]+[^\s"'<>]*''',
      caseSensitive: false,
    );

    for (final m in magnetRegex.allMatches(html)) {
      final mag = m.group(0)!;
      if (seenLocal.add(mag)) {
        final dnMatch = RegExp(r'dn=([^&]+)').firstMatch(mag);
        final title = dnMatch != null
            ? Uri.decodeComponent(dnMatch.group(1)!.replaceAll('+', ' '))
            : 'Magnet Torrent';
        found.add(
          SniffedResource(
            url: mag,
            title: title,
            category: FileCategory.torrent,
            qualityLabel: 'MAGNET',
            sourcePageUrl: baseUrl,
          ),
        );
      }
    }

    for (final m in attrRegex.allMatches(html)) {
      final raw = m.group(1)!.trim();
      if (raw.isEmpty || raw.startsWith('#') || raw.startsWith('javascript:')) {
        continue;
      }
      String resolved = raw;
      if (baseUri != null) {
        try {
          resolved = baseUri.resolve(raw).toString();
        } catch (_) {
          continue;
        }
      }
      if (!isDownloadableUrl(resolved)) continue;
      if (!seenLocal.add(resolved)) continue;

      final cat = FileCategoryExt.detect(resolved);
      found.add(
        SniffedResource(
          url: resolved,
          title: deriveFileName(resolved),
          category: cat,
          qualityLabel: _inferQuality(resolved),
          sourcePageUrl: baseUrl,
        ),
      );
    }

    for (final item in found) {
      if (_seenUrls.add(item.url)) {
        _resources.insert(0, item);
      }
    }
    if (found.isNotEmpty) notifyListeners();
    return found;
  }

  /// Fetches a webpage directly and sniffs all downloadable media/files on it.
  Future<List<SniffedResource>> grabPageUrl(String pageUrl) async {
    final uri = Uri.parse(pageUrl);
    final res = await http
        .get(uri, headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 15; PrismDM) AppleWebKit/537.36 Chrome/131.0.0.0 Mobile Safari/537.36',
        })
        .timeout(const Duration(seconds: 12));
    if (res.statusCode >= 400) {
      throw Exception('HTTP ${res.statusCode} loading $pageUrl');
    }
    return sniffFromHtml(res.body, baseUrl: pageUrl);
  }

  static bool isDownloadableUrl(String url) {
    final lower = url.toLowerCase().split('?').first;
    if (lower.startsWith('magnet:')) return true;
    const exts = [
      '.mp4',
      '.mkv',
      '.webm',
      '.mov',
      '.m3u8',
      '.mpd',
      '.mp3',
      '.flac',
      '.aac',
      '.m4a',
      '.ogg',
      '.wav',
      '.pdf',
      '.epub',
      '.docx',
      '.xlsx',
      '.pptx',
      '.zip',
      '.rar',
      '.7z',
      '.tar.gz',
      '.gz',
      '.iso',
      '.apk',
      '.xapk',
      '.ipa',
      '.dmg',
      '.exe',
      '.deb',
      '.torrent',
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
    ];
    return exts.any(lower.endsWith);
  }

  static String? _inferQuality(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('2160') || lower.contains('4k')) return '4K';
    if (lower.contains('1440')) return '1440p';
    if (lower.contains('1080')) return '1080p';
    if (lower.contains('720')) return '720p';
    if (lower.contains('480')) return '480p';
    if (lower.contains('.m3u8')) return 'HLS';
    if (lower.contains('.mpd')) return 'DASH';
    if (lower.contains('.flac')) return 'FLAC';
    if (lower.contains('.mp3')) return 'MP3';
    if (lower.contains('.pdf')) return 'PDF';
    if (lower.contains('.apk')) return 'APK';
    if (lower.contains('.zip') || lower.contains('.7z')) return 'ARCHIVE';
    return null;
  }

  /// JavaScript hook injected into the built-in browser to intercept
  /// `<video>`, `<audio>`, `<source>`, `fetch()`, and `XMLHttpRequest` media URLs.
  static String buildSnifferInjectionJs() => r'''
(function() {
  if (window.__prismSnifferInstalled) return;
  window.__prismSnifferInstalled = true;
  var mediaRe = /\.(mp4|mkv|webm|m3u8|mpd|mp3|flac|m4a|aac|pdf|zip|rar|7z|apk|iso|torrent)(\?|$)/i;
  function report(url, mime, title) {
    try {
      if (!url || typeof url !== 'string') return;
      var abs = new URL(url, window.location.href).href;
      if (window.PrismSniffer && (mediaRe.test(abs) || /^magnet:/i.test(abs) || (mime && /^(video|audio)\//i.test(mime)))) {
        window.PrismSniffer.postMessage(JSON.stringify({
          type: 'media',
          url: abs,
          mime: mime || '',
          title: title || document.title || ''
        }));
      }
    } catch (e) {}
  }
  function scanDom() {
    document.querySelectorAll('video, audio, source').forEach(function(el) {
      if (el.currentSrc) report(el.currentSrc, el.type || 'video/mp4');
      if (el.src) report(el.src, el.type || 'video/mp4');
    });
    document.querySelectorAll('a[href]').forEach(function(a) {
      if (mediaRe.test(a.href) || /^magnet:/i.test(a.href)) {
        report(a.href, '', a.textContent.trim());
      }
    });
  }
  var origFetch = window.fetch;
  if (origFetch) {
    window.fetch = function(input) {
      var u = typeof input === 'string' ? input : (input && input.url);
      if (u && mediaRe.test(u)) report(u, '');
      return origFetch.apply(this, arguments);
    };
  }
  var origXhrOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function(method, url) {
    if (url && mediaRe.test(String(url))) report(String(url), '');
    return origXhrOpen.apply(this, arguments);
  };
  scanDom();
  setInterval(scanDom, 2500);
})();
''';
}
