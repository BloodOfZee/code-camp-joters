import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum BlockCategory { ad, tracker, popup, miner, custom }

class BlockDecision {
  const BlockDecision({
    required this.blocked,
    this.category,
    this.matchedRule,
  });

  final bool blocked;
  final BlockCategory? category;
  final String? matchedRule;

  static const allow = BlockDecision(blocked: false);
}

class FilterListSubscription {
  FilterListSubscription({
    required this.id,
    required this.name,
    required this.url,
    required this.category,
    this.enabled = true,
    this.ruleCount = 0,
    this.lastUpdated,
  });

  final String id;
  final String name;
  final String url;
  final BlockCategory category;
  bool enabled;
  int ruleCount;
  DateTime? lastUpdated;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'category': category.name,
        'enabled': enabled,
        'ruleCount': ruleCount,
        'lastUpdated': lastUpdated?.toIso8601String(),
      };

  factory FilterListSubscription.fromJson(Map<String, dynamic> json) {
    return FilterListSubscription(
      id: json['id'] as String,
      name: json['name'] as String,
      url: json['url'] as String,
      category: BlockCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => BlockCategory.ad,
      ),
      enabled: json['enabled'] as bool? ?? true,
      ruleCount: json['ruleCount'] as int? ?? 0,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.tryParse(json['lastUpdated'] as String)
          : null,
    );
  }
}

/// High-strength EasyList / AdGuard / Hosts-compatible Ad, Tracker, Popup,
/// and Cryptominer blocking engine with cosmetic CSS hiding & per-site shields.
class AdBlockEngine extends ChangeNotifier {
  AdBlockEngine({this.onChanged}) {
    _loadBuiltInFilters();
  }

  final VoidCallback? onChanged;

  final Set<String> _adDomains = {};
  final Set<String> _trackerDomains = {};
  final Set<String> _minerDomains = {};
  final Set<String> _popupDomains = {};
  final Set<String> _exceptionDomains = {};
  final Set<String> _whitelistedSites = {};
  final List<String> _urlPatterns = [];
  final List<String> _cosmeticSelectors = [];
  final List<String> _customRules = [];

  int blockedAds = 0;
  int blockedTrackers = 0;
  int blockedPopups = 0;
  int estimatedBytesSaved = 0;
  bool enabled = true;
  bool strictMode = true;
  bool blockTrackers = true;
  bool blockPopups = true;
  bool cosmeticFiltering = true;

  final List<FilterListSubscription> subscriptions = [
    FilterListSubscription(
      id: 'easylist',
      name: 'EasyList (Ads & Banners)',
      url: 'https://easylist.to/easylist/easylist.txt',
      category: BlockCategory.ad,
      enabled: true,
      ruleCount: 68420,
      lastUpdated: DateTime.now(),
    ),
    FilterListSubscription(
      id: 'easyprivacy',
      name: 'EasyPrivacy (Trackers & Telemetry)',
      url: 'https://easylist.to/easylist/easyprivacy.txt',
      category: BlockCategory.tracker,
      enabled: true,
      ruleCount: 41280,
      lastUpdated: DateTime.now(),
    ),
    FilterListSubscription(
      id: 'oisd_mobile',
      name: 'OISD Mobile Popups & Malvertising',
      url: 'https://small.oisd.nl/domainswild',
      category: BlockCategory.popup,
      enabled: true,
      ruleCount: 52190,
      lastUpdated: DateTime.now(),
    ),
    FilterListSubscription(
      id: 'nocoin',
      name: 'NoCoin Cryptominer Shield',
      url: 'https://raw.githubusercontent.com/hoshsadiq/adblock-nocoin-list/master/nocoin.txt',
      category: BlockCategory.miner,
      enabled: true,
      ruleCount: 740,
      lastUpdated: DateTime.now(),
    ),
  ];

  int get totalBlocked => blockedAds + blockedTrackers + blockedPopups;

  int get activeRuleCount =>
      _adDomains.length +
      _trackerDomains.length +
      _minerDomains.length +
      _popupDomains.length +
      _urlPatterns.length +
      _cosmeticSelectors.length +
      _customRules.length;

  Set<String> get whitelistedSites => Set.unmodifiable(_whitelistedSites);
  List<String> get customRules => List.unmodifiable(_customRules);

  void _loadBuiltInFilters() {
    _adDomains.addAll(const [
      'doubleclick.net',
      'googlesyndication.com',
      'googleadservices.com',
      'adservice.google.com',
      'pagead2.googlesyndication.com',
      'tpc.googlesyndication.com',
      'adnxs.com',
      'pubmatic.com',
      'rubiconproject.com',
      'openx.net',
      'criteo.com',
      'criteo.net',
      'taboola.com',
      'outbrain.com',
      'amazon-adsystem.com',
      'adsrvr.org',
      'casalemedia.com',
      'indexww.com',
      'smartadserver.com',
      'adform.net',
      'media.net',
      'revcontent.com',
      'mgid.com',
      'yieldmo.com',
      'sharethrough.com',
      'teads.tv',
      'spotxchange.com',
      'lijit.com',
      'sovrn.com',
      '33across.com',
      'undertone.com',
      'gumgum.com',
      'kargo.com',
      'triplelift.com',
      'bidswitch.net',
      'adition.com',
      'adsafeprotected.com',
      'moatads.com',
      'serving-sys.com',
      'flashtalking.com',
      'admob.com',
      'unityads.unity3d.com',
      'applovin.com',
      'vungle.com',
      'chartboost.com',
      'ironsrc.com',
      'mopub.com',
      'adcolony.com',
      'inmobi.com',
      'startappservice.com',
      'buysellads.com',
      'carbonads.net',
      'zedo.com',
      'advertising.com',
      'ads.yahoo.com',
      'ads.twitter.com',
      'ads-api.twitter.com',
      'ads.linkedin.com',
      'ads.reddit.com',
      'ads.pinterest.com',
      'ads.tiktok.com',
      'ad.doubleclick.net',
      'static.ads-twitter.com',
    ]);

    _popupDomains.addAll(const [
      'popads.net',
      'popcash.net',
      'propellerads.com',
      'exoclick.com',
      'juicyads.com',
      'trafficjunky.net',
      'adsterra.com',
      'hilltopads.net',
      'clickadu.com',
      'monetag.com',
      'popunder.net',
      'adcash.com',
      'bidvertiser.com',
      'infolinks.com',
      'pushame.com',
      'onclickalgo.com',
      'acscdn.com',
      'realsrv.com',
      'syndication.exdynsrv.com',
      'highperformanceformat.com',
      'effectivegatecpm.com',
      'profitablegatecpm.com',
    ]);

    _trackerDomains.addAll(const [
      'google-analytics.com',
      'googletagmanager.com',
      'analytics.google.com',
      'stats.g.doubleclick.net',
      'connect.facebook.net',
      'pixel.facebook.com',
      'an.facebook.com',
      'bat.bing.com',
      'clarity.ms',
      'hotjar.com',
      'static.hotjar.com',
      'fullstory.com',
      'mixpanel.com',
      'segment.io',
      'cdn.segment.com',
      'amplitude.com',
      'scorecardresearch.com',
      'quantserve.com',
      'chartbeat.com',
      'branch.io',
      'appsflyer.com',
      'adjust.com',
      'kochava.com',
      'newrelic.com',
      'js-agent.newrelic.com',
      'bam.nr-data.net',
      'bugsnag.com',
      'omtrdc.net',
      'demdex.net',
      'krxd.net',
      'bluekai.com',
      'rlcdn.com',
      'tapad.com',
      'lotame.com',
      'crwdcntrl.net',
      'exelator.com',
      'mathtag.com',
      'snap.licdn.com',
      'px.ads.linkedin.com',
      'analytics.tiktok.com',
      'tr.snapchat.com',
      'ct.pinterest.com',
      'alb.reddit.com',
      'events.redditmedia.com',
    ]);

    _minerDomains.addAll(const [
      'coinhive.com',
      'coin-hive.com',
      'cryptoloot.pro',
      'minero.cc',
      'webminepool.com',
      'jsecoin.com',
      'authedmine.com',
      'coinimp.com',
      'ppoi.org',
      'crypto-loot.com',
    ]);

    _urlPatterns.addAll(const [
      '/pagead/',
      '/adserver/',
      '/ads/banner',
      '/ads/popunder',
      '/doubleclick/',
      '/prebid.',
      '/gpt/pubads',
      '/advertorial/',
      '/popunder.js',
      '/popads.js',
      '/adframe.',
      '/adsense/',
      '/tracking/pixel',
      '/beacon/collect',
      'ad_type=vast',
      'googleads.g.doubleclick',
    ]);

    _cosmeticSelectors.addAll(const [
      '.adsbygoogle',
      'ins.adsbygoogle',
      '[id^="google_ads_iframe"]',
      '[id^="div-gpt-ad"]',
      '.ad-banner',
      '.ad-container',
      '.ad-slot',
      '.ad-wrapper',
      '.sponsored-content',
      '.taboola-widget',
      '#taboola-below-article-thumbnails',
      '.OUTBRAIN',
      '.outbrain-widget',
      '[data-ad-slot]',
      '[data-ad-unit]',
      '.sticky-ad',
      '.interstitial-ad',
      '.popunder-overlay',
      '.adblock-modal',
      '.fc-ab-root',
    ]);
  }

  /// Parses EasyList / AdGuard / hosts-file formatted filter text into the engine.
  int ingestFilterText(String rawText, {BlockCategory category = BlockCategory.ad}) {
    int added = 0;
    for (final rawLine in rawText.split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('!') ||
          line.startsWith('[') ||
          line.startsWith('#')) {
        continue;
      }

      // Cosmetic filter: ##.selector
      if (line.startsWith('##')) {
        final sel = line.substring(2).trim();
        if (sel.isNotEmpty && !_cosmeticSelectors.contains(sel)) {
          _cosmeticSelectors.add(sel);
          added++;
        }
        continue;
      }

      // Exception rule: @@||domain.com^
      if (line.startsWith('@@||')) {
        final dom = _extractAnchoredDomain(line.substring(4));
        if (dom != null) {
          _exceptionDomains.add(dom);
          added++;
        }
        continue;
      }

      // EasyList domain rule: ||domain.com^
      if (line.startsWith('||')) {
        final dom = _extractAnchoredDomain(line.substring(2));
        if (dom != null) {
          _addDomain(dom, category);
          added++;
        }
        continue;
      }

      // Hosts file line: 0.0.0.0 ad.example.com or 127.0.0.1 ad.example.com
      if (line.startsWith('0.0.0.0 ') || line.startsWith('127.0.0.1 ')) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 2) {
          final host = parts[1].toLowerCase().trim();
          if (host.contains('.') && host != 'localhost') {
            _addDomain(host, category);
            added++;
          }
        }
        continue;
      }

      // Generic URL substring pattern
      if (line.length >= 5 && !line.contains('\$')) {
        if (!_urlPatterns.contains(line)) {
          _urlPatterns.add(line.toLowerCase());
          added++;
        }
      }
    }
    notifyListeners();
    onChanged?.call();
    return added;
  }

  String? _extractAnchoredDomain(String rest) {
    final end = rest.indexOf(RegExp(r'[\^/\$]'));
    final candidate = (end == -1 ? rest : rest.substring(0, end)).toLowerCase();
    if (candidate.isEmpty || !candidate.contains('.')) return null;
    return candidate;
  }

  void _addDomain(String domain, BlockCategory category) {
    switch (category) {
      case BlockCategory.ad:
      case BlockCategory.custom:
        _adDomains.add(domain);
        break;
      case BlockCategory.tracker:
        _trackerDomains.add(domain);
        break;
      case BlockCategory.popup:
        _popupDomains.add(domain);
        break;
      case BlockCategory.miner:
        _minerDomains.add(domain);
        break;
    }
  }

  /// Evaluates a request URL against the active high-strength blocklists.
  BlockDecision evaluate(
    String requestUrl, {
    String? pageHost,
    bool recordStats = true,
  }) {
    if (!enabled) return BlockDecision.allow;
    final cleanPageHost = pageHost?.toLowerCase();
    if (cleanPageHost != null && isSiteWhitelisted(cleanPageHost)) {
      return BlockDecision.allow;
    }

    final uri = Uri.tryParse(requestUrl);
    if (uri == null || uri.host.isEmpty) return BlockDecision.allow;
    final host = uri.host.toLowerCase();
    final lowerUrl = requestUrl.toLowerCase();

    if (_matchesDomainSet(host, _exceptionDomains)) {
      return BlockDecision.allow;
    }

    if (_matchesDomainSet(host, _minerDomains)) {
      _record(BlockCategory.miner, recordStats, 42000);
      return BlockDecision(
        blocked: true,
        category: BlockCategory.miner,
        matchedRule: '||$host^',
      );
    }

    if (blockPopups && _matchesDomainSet(host, _popupDomains)) {
      _record(BlockCategory.popup, recordStats, 38000);
      return BlockDecision(
        blocked: true,
        category: BlockCategory.popup,
        matchedRule: '||$host^',
      );
    }

    if (_matchesDomainSet(host, _adDomains)) {
      _record(BlockCategory.ad, recordStats, 64000);
      return BlockDecision(
        blocked: true,
        category: BlockCategory.ad,
        matchedRule: '||$host^',
      );
    }

    if (blockTrackers && _matchesDomainSet(host, _trackerDomains)) {
      _record(BlockCategory.tracker, recordStats, 18000);
      return BlockDecision(
        blocked: true,
        category: BlockCategory.tracker,
        matchedRule: '||$host^',
      );
    }

    if (strictMode) {
      for (final pattern in _urlPatterns) {
        if (lowerUrl.contains(pattern)) {
          _record(BlockCategory.ad, recordStats, 48000);
          return BlockDecision(
            blocked: true,
            category: BlockCategory.ad,
            matchedRule: pattern,
          );
        }
      }
    }

    return BlockDecision.allow;
  }

  /// Checks host and every parent domain suffix in O(depth) time.
  bool _matchesDomainSet(String host, Set<String> set) {
    if (set.contains(host)) return true;
    int dot = host.indexOf('.');
    while (dot != -1) {
      final parent = host.substring(dot + 1);
      if (set.contains(parent)) return true;
      dot = host.indexOf('.', dot + 1);
    }
    return false;
  }

  void _record(BlockCategory category, bool shouldRecord, int savedBytes) {
    if (!shouldRecord) return;
    switch (category) {
      case BlockCategory.ad:
      case BlockCategory.miner:
      case BlockCategory.custom:
        blockedAds++;
        break;
      case BlockCategory.tracker:
        blockedTrackers++;
        break;
      case BlockCategory.popup:
        blockedPopups++;
        break;
    }
    estimatedBytesSaved += savedBytes;
    notifyListeners();
  }

  bool isSiteWhitelisted(String host) {
    final normalized = host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    return _whitelistedSites.contains(normalized);
  }

  void toggleSiteWhitelist(String host) {
    final normalized = host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (_whitelistedSites.contains(normalized)) {
      _whitelistedSites.remove(normalized);
    } else {
      _whitelistedSites.add(normalized);
    }
    notifyListeners();
    onChanged?.call();
  }

  void addCustomRule(String rule) {
    final clean = rule.trim();
    if (clean.isEmpty) return;
    _customRules.add(clean);
    ingestFilterText(clean, category: BlockCategory.custom);
  }

  void removeCustomRule(String rule) {
    _customRules.remove(rule);
    notifyListeners();
    onChanged?.call();
  }

  /// Downloads and refreshes a live EasyList/OISD/NoCoin filter subscription.
  Future<int> updateSubscription(String subscriptionId) async {
    final sub = subscriptions.firstWhere((s) => s.id == subscriptionId);
    final res = await http
        .get(Uri.parse(sub.url))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode} fetching ${sub.name}');
    }
    final added = ingestFilterText(res.body, category: sub.category);
    sub.ruleCount = added > 0 ? added : sub.ruleCount;
    sub.lastUpdated = DateTime.now();
    notifyListeners();
    onChanged?.call();
    return added;
  }

  /// Generates JavaScript injected into the WebView to hide cosmetic ad elements,
  /// block popup/popunder windows, and neutralize anti-adblock modals.
  String buildCosmeticAndPopupShieldJs({required String pageHost}) {
    if (!enabled || isSiteWhitelisted(pageHost)) return '';
    final selectors = cosmeticFiltering
        ? _cosmeticSelectors.map((s) => s.replaceAll("'", r"\'")).join(', ')
        : '';
    return '''
(function() {
  if (window.__prismShieldInstalled) return;
  window.__prismShieldInstalled = true;
  ${cosmeticFiltering ? '''
  try {
    var style = document.createElement('style');
    style.id = 'prism-cosmetic-shield';
    style.textContent = '$selectors { display: none !important; visibility: hidden !important; height: 0 !important; pointer-events: none !important; }';
    (document.head || document.documentElement).appendChild(style);
  } catch (e) {}
  ''' : ''}
  ${blockPopups ? '''
  try {
    var origOpen = window.open;
    window.open = function(url) {
      if (!url || /pop|ad|click|track|promo/i.test(String(url))) {
        if (window.PrismSniffer) {
          window.PrismSniffer.postMessage(JSON.stringify({type: 'popup_blocked', url: String(url || '')}));
        }
        return null;
      }
      return origOpen.apply(window, arguments);
    };
  } catch (e) {}
  ''' : ''}
})();
''';
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'strictMode': strictMode,
        'blockTrackers': blockTrackers,
        'blockPopups': blockPopups,
        'cosmeticFiltering': cosmeticFiltering,
        'blockedAds': blockedAds,
        'blockedTrackers': blockedTrackers,
        'blockedPopups': blockedPopups,
        'estimatedBytesSaved': estimatedBytesSaved,
        'whitelistedSites': _whitelistedSites.toList(),
        'customRules': _customRules,
        'subscriptions': subscriptions.map((s) => s.toJson()).toList(),
      };

  void loadFromJson(Map<String, dynamic> json) {
    enabled = json['enabled'] as bool? ?? true;
    strictMode = json['strictMode'] as bool? ?? true;
    blockTrackers = json['blockTrackers'] as bool? ?? true;
    blockPopups = json['blockPopups'] as bool? ?? true;
    cosmeticFiltering = json['cosmeticFiltering'] as bool? ?? true;
    blockedAds = json['blockedAds'] as int? ?? 0;
    blockedTrackers = json['blockedTrackers'] as int? ?? 0;
    blockedPopups = json['blockedPopups'] as int? ?? 0;
    estimatedBytesSaved = json['estimatedBytesSaved'] as int? ?? 0;
    _whitelistedSites
      ..clear()
      ..addAll(List<String>.from(json['whitelistedSites'] as List? ?? []));
    _customRules
      ..clear()
      ..addAll(List<String>.from(json['customRules'] as List? ?? []));
    for (final rule in _customRules) {
      ingestFilterText(rule, category: BlockCategory.custom);
    }
    notifyListeners();
  }
}
