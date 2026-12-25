import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/download_models.dart';
import '../services/adblock_engine.dart';
import '../services/app_controller.dart';
import '../services/media_sniffer.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';

/// Built-in 1DM+-style privacy browser with High-Strength EasyList Ad Blocker,
/// real-time Media/HLS/MP4 Sniffer, multi-tab switcher, Incognito mode,
/// and foldered Bookmarks backed up to cloud storage.
class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  late final TextEditingController _addressCtrl;
  WebViewController? _webViewController;
  bool _isNativeWebViewSupported = false;
  final TextEditingController _adTestCtrl = TextEditingController(
    text: 'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',
  );
  BlockDecision? _lastTestDecision;

  @override
  void initState() {
    super.initState();
    _addressCtrl = TextEditingController(
      text: widget.controller.activeTab.url,
    );
    _isNativeWebViewSupported = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    if (_isNativeWebViewSupported) {
      try {
        _initNativeWebView();
      } catch (_) {
        _isNativeWebViewSupported = false;
        _webViewController = null;
      }
    }
  }

  void _initNativeWebView() {
    final tab = widget.controller.activeTab;
    final wv = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(widget.controller.settings.userAgent)
      ..addJavaScriptChannel(
        'PrismSniffer',
        onMessageReceived: (msg) => _handleJsBridge(msg.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            final pageHost = Uri.tryParse(tab.url)?.host;
            final decision = widget.controller.adBlockEngine.evaluate(
              req.url,
              pageHost: pageHost,
            );
            if (decision.blocked) {
              tab.blockedOnTab++;
              return NavigationDecision.prevent;
            }
            if (MediaSniffer.isDownloadableUrl(req.url) &&
                !req.url.endsWith('.html')) {
              widget.controller.mediaSniffer.recordCandidate(
                url: req.url,
                sourcePageUrl: tab.url,
              );
            }
            return NavigationDecision.navigate;
          },
          onProgress: (progress) {
            if (!mounted) return;
            setState(() {
              tab.isLoading = progress < 100;
              tab.loadProgress = progress / 100.0;
            });
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            tab.url = url;
            _addressCtrl.text = url;
            final host = Uri.tryParse(url)?.host ?? '';
            final shieldJs = widget.controller.adBlockEngine
                .buildCosmeticAndPopupShieldJs(pageHost: host);
            if (shieldJs.isNotEmpty) {
              await _webViewController?.runJavaScript(shieldJs);
            }
            await _webViewController
                ?.runJavaScript(MediaSniffer.buildSnifferInjectionJs());
            final title = await _webViewController?.getTitle();
            if (title != null && title.isNotEmpty) {
              tab.title = title;
            }
            setState(() => tab.isLoading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(tab.url));
    _webViewController = wv;
  }

  void _handleJsBridge(String payload) {
    try {
      final map = jsonDecode(payload) as Map<String, dynamic>;
      final type = map['type'] as String?;
      if (type == 'popup_blocked') {
        widget.controller.adBlockEngine.blockedPopups++;
        widget.controller.activeTab.blockedOnTab++;
      } else if (type == 'media') {
        widget.controller.mediaSniffer.recordCandidate(
          url: map['url'] as String? ?? '',
          mimeType: map['mime'] as String?,
          title: map['title'] as String?,
          sourcePageUrl: widget.controller.activeTab.url,
        );
      }
    } catch (_) {}
  }

  void _navigateTo(String rawInput) {
    var input = rawInput.trim();
    if (input.isEmpty) return;
    if (!input.startsWith('http://') && !input.startsWith('https://')) {
      if (input.contains('.') && !input.contains(' ')) {
        input = 'https://$input';
      } else {
        input = 'https://duckduckgo.com/?q=${Uri.encodeComponent(input)}';
      }
    }

    final tab = widget.controller.activeTab;
    final decision = widget.controller.adBlockEngine.evaluate(input);
    if (decision.blocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Blocked by Prism Shield (${decision.category?.name.toUpperCase()}: ${decision.matchedRule})',
          ),
        ),
      );
      return;
    }

    setState(() {
      tab.url = input;
      tab.title = Uri.tryParse(input)?.host ?? input;
      _addressCtrl.text = input;
    });

    if (_isNativeWebViewSupported) {
      _webViewController?.loadRequest(Uri.parse(input));
    }
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _adTestCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final tab = widget.controller.activeTab;
    final adBlock = widget.controller.adBlockEngine;
    final sniffer = widget.controller.mediaSniffer;
    final isBookmarked = widget.controller.isBookmarked(tab.url);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Floating Liquid Glass Omnibox + Shield + Media Sniffer Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: LiquidGlassSurface(
              borderRadius: 28,
              elevated: true,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      // High-Strength AdBlock Shield button
                      LiquidGlassIconButton(
                        icon: adBlock.enabled
                            ? Icons.shield_rounded
                            : Icons.shield_outlined,
                        tooltip: 'Prism AdBlock Shield',
                        size: 38,
                        iconSize: 20,
                        color: adBlock.enabled
                            ? tokens.success
                            : tokens.textTertiary,
                        badgeCount: adBlock.totalBlocked,
                        onPressed: () => _showAdBlockShieldSheet(context),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _addressCtrl,
                          textInputAction: TextInputAction.go,
                          onSubmitted: _navigateTo,
                          style: const TextStyle(fontSize: 13.5),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            hintText: 'Search or enter URL...',
                            prefixIcon: Icon(
                              tab.isIncognito
                                  ? Icons.visibility_off_rounded
                                  : Icons.lock_rounded,
                              size: 16,
                              color: tab.isIncognito
                                  ? tokens.violet
                                  : tokens.success,
                            ),
                            suffixIcon: IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                isBookmarked
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 19,
                                color: isBookmarked
                                    ? tokens.warning
                                    : tokens.textSecondary,
                              ),
                              onPressed: () {
                                if (isBookmarked) {
                                  final existing = widget.controller.bookmarks
                                      .firstWhere((b) => b.url == tab.url);
                                  widget.controller.removeBookmark(existing.id);
                                } else {
                                  widget.controller.addBookmark(
                                    title: tab.title,
                                    url: tab.url,
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Live Media Sniffer button
                      LiquidGlassIconButton(
                        icon: Icons.radar_rounded,
                        tooltip: 'Sniffed Media & Streams',
                        size: 38,
                        iconSize: 20,
                        accentFill: sniffer.count > 0,
                        badgeCount: sniffer.count,
                        onPressed: () => _showSnifferSheet(context),
                      ),
                      const SizedBox(width: 6),
                      // Tabs Switcher pill
                      GestureDetector(
                        onTap: () => _showTabSwitcherSheet(context),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: tab.isIncognito
                                  ? tokens.violet
                                  : tokens.textPrimary,
                              width: 1.6,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '${widget.controller.browserTabs.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: tab.isIncognito
                                    ? tokens.violet
                                    : tokens.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (tab.isLoading) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: tab.loadProgress > 0 ? tab.loadProgress : null,
                        minHeight: 2.5,
                        color: tokens.accent,
                        backgroundColor: tokens.divider,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Main Browser Viewport
          Expanded(
            child: _isNativeWebViewSupported && _webViewController != null
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 92),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: WebViewWidget(controller: _webViewController!),
                    ),
                  )
                : _buildInteractiveWebDashboard(context, tokens),
          ),
        ],
      ),
    );
  }

  /// Cross-platform interactive browser home, Speed Dial bookmarks, live EasyList
  /// URL tester, and Media Sniffer sandbox (used on Flutter Web / Desktop previews).
  Widget _buildInteractiveWebDashboard(
    BuildContext context,
    LiquidGlassTokens tokens,
  ) {
    final adBlock = widget.controller.adBlockEngine;
    final sniffer = widget.controller.mediaSniffer;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 118),
      children: [
        // High-Strength AdBlock Shield Summary Card
        LiquidGlassSurface(
          borderRadius: 26,
          elevated: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [tokens.success, tokens.accentCyan],
                      ),
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prism Shield — High Strength',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'EasyList + EasyPrivacy + OISD Popups + NoCoin',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: adBlock.enabled,
                    onChanged: (v) => widget.controller
                        .updateSettings((s) => s.adBlockEnabled = v),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _ShieldStatTile(
                    label: 'Ads',
                    value: '${adBlock.blockedAds}',
                    color: tokens.danger,
                  ),
                  const SizedBox(width: 8),
                  _ShieldStatTile(
                    label: 'Trackers',
                    value: '${adBlock.blockedTrackers}',
                    color: tokens.warning,
                  ),
                  const SizedBox(width: 8),
                  _ShieldStatTile(
                    label: 'Popups',
                    value: '${adBlock.blockedPopups}',
                    color: tokens.violet,
                  ),
                  const SizedBox(width: 8),
                  _ShieldStatTile(
                    label: 'Saved',
                    value: formatBytes(adBlock.estimatedBytesSaved, decimals: 0),
                    color: tokens.success,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Test URL against High-Strength Filter Engine',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _adTestCtrl,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'https://pagead2.googlesyndication.com/...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LiquidGlassButton(
                    label: 'Test',
                    primary: true,
                    compact: true,
                    onPressed: () {
                      final decision = adBlock.evaluate(_adTestCtrl.text.trim());
                      setState(() => _lastTestDecision = decision);
                    },
                  ),
                ],
              ),
              if (_lastTestDecision != null) ...[
                const SizedBox(height: 10),
                LiquidBadge(
                  label: _lastTestDecision!.blocked
                      ? 'BLOCKED (${_lastTestDecision!.category?.name.toUpperCase()} • ${_lastTestDecision!.matchedRule})'
                      : 'ALLOWED (Clean URL)',
                  color: _lastTestDecision!.blocked
                      ? tokens.danger
                      : tokens.success,
                  icon: _lastTestDecision!.blocked
                      ? Icons.gpp_good_rounded
                      : Icons.check_circle_rounded,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Media & Stream Sniffer Quick-Scan Card
        LiquidGlassSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.radar_rounded, color: tokens.accent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Live Media & Stream Sniffer',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  LiquidBadge(
                    label: '${sniffer.count} Captured',
                    color: tokens.accent,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Intercepts HLS (.m3u8), DASH (.mpd), MP4, FLAC, PDFs, APKs, and magnet links automatically while browsing.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LiquidGlassButton(
                    label: 'Scan Sample Media Page',
                    icon: Icons.auto_awesome_rounded,
                    compact: true,
                    primary: true,
                    onPressed: () {
                      sniffer.sniffFromHtml(
                        '''
                        <video src="https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4"></video>
                        <source src="https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8">
                        <a href="https://cdn.example.com/audio/LoFi_Focus_1080p.flac">FLAC Audio</a>
                        <a href="https://cdn.example.com/docs/Flutter_LiquidGlass_Guide.pdf">Design PDF</a>
                        <a href="magnet:?xt=urn:btih:08ada5a7a6183aae1e09d831df6748d566095a10&dn=Sintel+4K+Open+Movie">Sintel Magnet</a>
                        ''',
                        baseUrl: widget.controller.activeTab.url,
                      );
                      _showSnifferSheet(context);
                    },
                  ),
                  LiquidGlassButton(
                    label: 'Manage Filter Lists',
                    icon: Icons.tune_rounded,
                    compact: true,
                    onPressed: () => _showAdBlockShieldSheet(context),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Cloud-Synced Bookmarks Speed Dial
        Row(
          children: [
            Text(
              'Cloud Bookmarks',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            LiquidGlassButton(
              label: 'Add Bookmark',
              icon: Icons.bookmark_add_rounded,
              compact: true,
              onPressed: () => _showAddBookmarkSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...widget.controller.bookmarks.map((bm) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LiquidGlassSurface(
              borderRadius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => _navigateTo(bm.url),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: tokens.accent.withValues(alpha: 0.16),
                    ),
                    child: Center(
                      child: Text(
                        bm.title.isNotEmpty ? bm.title[0].toUpperCase() : 'B',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: tokens.accent,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bm.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          '${bm.folder} • ${bm.url}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: tokens.textTertiary,
                    ),
                    onPressed: () => widget.controller.removeBookmark(bm.id),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _showAdBlockShieldSheet(BuildContext context) {
    final adBlock = widget.controller.adBlockEngine;
    final customRuleCtrl = TextEditingController();
    final pageHost = Uri.tryParse(widget.controller.activeTab.url)?.host ?? '';

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final tokens = LiquidGlassTokens.of(ctx);
          final whitelisted =
              pageHost.isNotEmpty && adBlock.isSiteWhitelisted(pageHost);
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_rounded, color: tokens.success, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'High-Strength Ad Blocker',
                        style: Theme.of(ctx).textTheme.headlineSmall,
                      ),
                    ),
                    LiquidBadge(
                      label: '${adBlock.activeRuleCount}+ rules',
                      color: tokens.success,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (pageHost.isNotEmpty)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Shield active on $pageHost'),
                    subtitle: Text(
                      whitelisted
                          ? 'Site is currently whitelisted'
                          : 'Blocking ads, trackers, and popups',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                    value: !whitelisted,
                    onChanged: (_) {
                      adBlock.toggleSiteWhitelist(pageHost);
                      setSheetState(() {});
                    },
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Strict URL & Script Blocking'),
                  value: widget.controller.settings.adBlockStrictMode,
                  onChanged: (v) {
                    widget.controller
                        .updateSettings((s) => s.adBlockStrictMode = v);
                    setSheetState(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cosmetic Element Hiding'),
                  value: widget.controller.settings.cosmeticFiltering,
                  onChanged: (v) {
                    widget.controller
                        .updateSettings((s) => s.cosmeticFiltering = v);
                    setSheetState(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aggressive Popup & Popunder Blocker'),
                  value: widget.controller.settings.blockPopups,
                  onChanged: (v) {
                    widget.controller.updateSettings((s) => s.blockPopups = v);
                    setSheetState(() {});
                  },
                ),
                const Divider(),
                Text(
                  'Filter List Subscriptions',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                ...adBlock.subscriptions.map((sub) {
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(sub.name),
                    subtitle: Text('${sub.ruleCount} rules'),
                    trailing: IconButton(
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                      tooltip: 'Update list',
                      onPressed: () async {
                        try {
                          await adBlock.updateSubscription(sub.id);
                          setSheetState(() {});
                        } catch (_) {}
                      },
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: customRuleCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Add custom rule (e.g. ||ads.site.com^)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    LiquidGlassButton(
                      label: 'Add',
                      primary: true,
                      compact: true,
                      onPressed: () {
                        adBlock.addCustomRule(customRuleCtrl.text);
                        customRuleCtrl.clear();
                        setSheetState(() {});
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSnifferSheet(BuildContext context) {
    final sniffer = widget.controller.mediaSniffer;
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final tokens = LiquidGlassTokens.of(ctx);
          final items = sniffer.resources;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Sniffed Media (${items.length})',
                    style: Theme.of(ctx).textTheme.headlineSmall,
                  ),
                  const Spacer(),
                  if (items.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        sniffer.clear();
                        setSheetState(() {});
                      },
                      child: const Text('Clear'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Browse any site with video, audio, or direct files and PrismDM will capture downloadable streams here.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final res = items[i];
                      final color = res.category.accentColor(tokens.isDark);
                      return LiquidGlassSurface(
                        borderRadius: 18,
                        subtle: true,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(res.category.icon, color: color),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    res.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      if (res.qualityLabel != null) ...[
                                        LiquidBadge(
                                          label: res.qualityLabel!,
                                          color: color,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Expanded(
                                        child: Text(
                                          res.url,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              Theme.of(ctx).textTheme.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            LiquidGlassIconButton(
                              icon: Icons.download_rounded,
                              accentFill: true,
                              size: 36,
                              iconSize: 18,
                              onPressed: () async {
                                if (res.url.startsWith('magnet:')) {
                                  await widget.controller.torrentEngine
                                      .addMagnet(res.url);
                                } else {
                                  await widget.controller.downloadEngine
                                      .enqueue(
                                    url: res.url,
                                    fileName: res.title,
                                    category: res.category,
                                  );
                                }
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text('Queued ${res.title}'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _showTabSwitcherSheet(BuildContext context) {
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Browser Tabs', style: Theme.of(ctx).textTheme.headlineSmall),
              const Spacer(),
              LiquidGlassButton(
                label: 'Private',
                icon: Icons.visibility_off_rounded,
                compact: true,
                onPressed: () {
                  widget.controller.openNewTab(incognito: true);
                  Navigator.pop(ctx);
                },
              ),
              const SizedBox(width: 8),
              LiquidGlassButton(
                label: 'New Tab',
                icon: Icons.add_rounded,
                primary: true,
                compact: true,
                onPressed: () {
                  widget.controller.openNewTab();
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(widget.controller.browserTabs.length, (i) {
            final t = widget.controller.browserTabs[i];
            final active = i == widget.controller.activeTabIndex;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LiquidGlassSurface(
                borderRadius: 18,
                elevated: active,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onTap: () {
                  widget.controller.switchTab(i);
                  _addressCtrl.text = t.url;
                  if (_isNativeWebViewSupported) {
                    _webViewController?.loadRequest(Uri.parse(t.url));
                  }
                  Navigator.pop(ctx);
                },
                child: Row(
                  children: [
                    Icon(
                      t.isIncognito
                          ? Icons.visibility_off_rounded
                          : Icons.public_rounded,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.titleSmall,
                          ),
                          Text(
                            t.url,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        widget.controller.closeTab(i);
                        Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _showAddBookmarkSheet(BuildContext context) {
    final titleCtrl = TextEditingController(text: widget.controller.activeTab.title);
    final urlCtrl = TextEditingController(text: widget.controller.activeTab.url);
    final folderCtrl = TextEditingController(text: 'General');

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Save Cloud Bookmark',
              style: Theme.of(ctx).textTheme.headlineSmall),
          const SizedBox(height: 12),
          TextField(
            controller: titleCtrl,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: urlCtrl,
            decoration: const InputDecoration(labelText: 'URL'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: folderCtrl,
            decoration: const InputDecoration(labelText: 'Folder'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: LiquidGlassButton(
              label: 'Save Bookmark',
              icon: Icons.bookmark_rounded,
              primary: true,
              onPressed: () {
                widget.controller.addBookmark(
                  title: titleCtrl.text,
                  url: urlCtrl.text,
                  folder: folderCtrl.text,
                );
                Navigator.pop(ctx);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ShieldStatTile extends StatelessWidget {
  const _ShieldStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: color.withValues(alpha: tokens.isDark ? 0.16 : 0.10),
          border: Border.all(
            color: color.withValues(alpha: 0.28),
            width: 0.9,
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}
