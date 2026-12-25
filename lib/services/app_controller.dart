import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/browser_and_cloud_models.dart';
import '../models/download_models.dart';
import 'adblock_engine.dart';
import 'backup_service.dart';
import 'download_engine.dart';
import 'media_sniffer.dart';
import 'torrent_engine.dart';

/// Root state coordinator for PrismDM unifying downloads, torrents,
/// ad-blocking browser, bookmarks, clipboard monitor, and cloud backup.
class AppController extends ChangeNotifier {
  AppController() {
    downloadEngine = DownloadEngine(onPersistRequested: _scheduleSave);
    adBlockEngine = AdBlockEngine(onChanged: _scheduleSave);
    mediaSniffer = MediaSniffer();
    torrentEngine = TorrentEngine(onPersistRequested: _scheduleSave);

    downloadEngine.addListener(notifyListeners);
    adBlockEngine.addListener(notifyListeners);
    mediaSniffer.addListener(notifyListeners);
    torrentEngine.addListener(notifyListeners);
  }

  static const _storageKey = 'prism_dm_state_v1';

  late final DownloadEngine downloadEngine;
  late final AdBlockEngine adBlockEngine;
  late final MediaSniffer mediaSniffer;
  late final TorrentEngine torrentEngine;

  final List<BookmarkItem> bookmarks = [];
  final List<BrowserTabModel> browserTabs = [
    BrowserTabModel(
      id: 'tab_1',
      title: 'Prism Start',
      url: 'https://duckduckgo.com',
    ),
  ];
  int activeTabIndex = 0;

  CloudAccount cloudAccount = CloudAccount();
  final List<BackupSnapshotMeta> backupHistory = [];

  String? clipboardCandidateUrl;
  String? _dismissedClipboardUrl;
  bool initialized = false;
  bool _saveScheduled = false;

  DownloadSettings get settings => downloadEngine.settings;
  ThemeMode get themeMode => downloadEngine.settings.themeMode;

  BrowserTabModel get activeTab =>
      browserTabs[activeTabIndex.clamp(0, browserTabs.length - 1)];

  Future<void> initialize() async {
    if (initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        _hydrateFromJson(jsonDecode(raw) as Map<String, dynamic>);
      } else {
        _seedInitialShowcaseState();
      }
    } catch (_) {
      _seedInitialShowcaseState();
    }
    initialized = true;
    notifyListeners();
  }

  void _seedInitialShowcaseState() {
    // Rich realistic starter state so the user can immediately interact with
    // multi-part threads, categories, torrents, bookmarks, and ad-block shields.
    final now = DateTime.now();
    downloadEngine.loadTasks([
      DownloadTask(
        id: 'seed_dl_1',
        url: 'https://releases.ubuntu.com/24.04/ubuntu-24.04.2-desktop-amd64.iso',
        fileName: 'ubuntu-24.04.2-desktop-amd64.iso',
        category: FileCategory.archive,
        savePath: '/PrismDM/Compressed/ubuntu-24.04.2-desktop-amd64.iso',
        totalBytes: 6184752906,
        downloadedBytes: 4205631976,
        status: DownloadStatus.paused,
        supportsRange: true,
        threadCount: 8,
        segments: List.generate(8, (i) {
          final chunk = 6184752906 ~/ 8;
          final ratios = [1.0, 0.84, 0.62, 0.91, 0.55, 0.72, 0.44, 0.36];
          return DownloadSegment(
            index: i,
            startByte: i * chunk,
            endByte: (i + 1) * chunk - 1,
            downloadedBytes: (chunk * ratios[i]).round(),
            status: ratios[i] >= 1.0
                ? SegmentStatus.completed
                : SegmentStatus.idle,
          );
        }),
        createdAt: now.subtract(const Duration(minutes: 14)),
      ),
      DownloadTask(
        id: 'seed_dl_2',
        url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
        fileName: 'BigBuckBunny_4K_HDR.mp4',
        category: FileCategory.video,
        savePath: '/PrismDM/Video/BigBuckBunny_4K_HDR.mp4',
        totalBytes: 158008374,
        downloadedBytes: 158008374,
        status: DownloadStatus.completed,
        supportsRange: true,
        threadCount: 16,
        segments: List.generate(
          8,
          (i) => DownloadSegment(
            index: i,
            startByte: i * 19751046,
            endByte: (i + 1) * 19751046 - 1,
            downloadedBytes: 19751046,
            status: SegmentStatus.completed,
          ),
        ),
        createdAt: now.subtract(const Duration(hours: 2)),
        completedAt: now.subtract(const Duration(hours: 1, minutes: 58)),
      ),
      DownloadTask(
        id: 'seed_dl_3',
        url: 'https://cdn.prismdm.app/releases/LiquidGlass_Design_Spec_2026.pdf',
        fileName: 'LiquidGlass_Design_Spec_2026.pdf',
        category: FileCategory.document,
        savePath: '/PrismDM/Documents/LiquidGlass_Design_Spec_2026.pdf',
        totalBytes: 24680120,
        downloadedBytes: 24680120,
        status: DownloadStatus.completed,
        supportsRange: true,
        threadCount: 4,
        createdAt: now.subtract(const Duration(hours: 5)),
        completedAt: now.subtract(const Duration(hours: 4, minutes: 59)),
      ),
      DownloadTask(
        id: 'seed_dl_4',
        url: 'https://cdn.prismdm.app/audio/Ambient_Synth_Sessions_FLAC.flac',
        fileName: 'Ambient_Synth_Sessions_FLAC.flac',
        category: FileCategory.audio,
        savePath: '/PrismDM/Audio/Ambient_Synth_Sessions_FLAC.flac',
        totalBytes: 84210000,
        downloadedBytes: 84210000,
        status: DownloadStatus.completed,
        supportsRange: true,
        threadCount: 8,
        createdAt: now.subtract(const Duration(days: 1)),
        completedAt: now.subtract(const Duration(days: 1)),
      ),
    ]);

    torrentEngine.loadTorrents([
      TorrentTask(
        id: 'seed_tor_1',
        infoHash: 'dd8255ecdc7ca55fb0bbf81323d87062db1f6d1c',
        name: 'Big Buck Bunny (Open Movie 4K Archive)',
        magnetUri:
            'magnet:?xt=urn:btih:dd8255ecdc7ca55fb0bbf81323d87062db1f6d1c&dn=Big+Buck+Bunny',
        totalBytes: 276134947,
        downloadedBytes: 179487715,
        uploadedBytes: 64200000,
        seeders: 142,
        leechers: 19,
        pieceCount: 64,
        sequentialMode: true,
        status: TorrentStatus.paused,
        trackers: [
          'udp://tracker.opentrackr.org:1337/announce',
          'udp://open.stealth.si:80/announce',
        ],
        files: [
          TorrentFileEntry(
            path: 'Big Buck Bunny.mp4',
            length: 276134947 - 140000,
            downloadedBytes: 179347715,
          ),
          TorrentFileEntry(
            path: 'Big Buck Bunny.en.srt',
            length: 140000,
            downloadedBytes: 140000,
          ),
        ],
        pieceMap: List.generate(64, (i) => i < 41),
      ),
    ]);

    bookmarks.addAll([
      BookmarkItem(
        id: 'bm_1',
        title: 'Internet Archive Media',
        url: 'https://archive.org',
        folder: 'Media',
      ),
      BookmarkItem(
        id: 'bm_2',
        title: 'Ubuntu Releases',
        url: 'https://releases.ubuntu.com',
        folder: 'Open Source',
      ),
      BookmarkItem(
        id: 'bm_3',
        title: 'GitHub Trending',
        url: 'https://github.com/trending',
        folder: 'Dev',
      ),
      BookmarkItem(
        id: 'bm_4',
        title: 'Blender Open Movies',
        url: 'https://studio.blender.org/films',
        folder: 'Media',
      ),
      BookmarkItem(
        id: 'bm_5',
        title: 'DuckDuckGo Privacy Search',
        url: 'https://duckduckgo.com',
        folder: 'General',
      ),
    ]);

    adBlockEngine.blockedAds = 184;
    adBlockEngine.blockedTrackers = 96;
    adBlockEngine.blockedPopups = 23;
    adBlockEngine.estimatedBytesSaved = 18420000;
  }

  void _hydrateFromJson(Map<String, dynamic> map) {
    if (map['settings'] is Map) {
      downloadEngine.settings = DownloadSettings.fromJson(
        Map<String, dynamic>.from(map['settings'] as Map),
      );
    }
    if (map['downloads'] is List) {
      downloadEngine.loadTasks(
        (map['downloads'] as List)
            .map((e) => DownloadTask.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    }
    if (map['torrents'] is List) {
      torrentEngine.loadTorrents(
        (map['torrents'] as List)
            .map((e) => TorrentTask.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    }
    if (map['adBlock'] is Map) {
      adBlockEngine.loadFromJson(
        Map<String, dynamic>.from(map['adBlock'] as Map),
      );
    }
    if (map['bookmarks'] is List) {
      bookmarks
        ..clear()
        ..addAll(
          (map['bookmarks'] as List)
              .map((e) => BookmarkItem.fromJson(e as Map<String, dynamic>)),
        );
    }
    if (map['cloudAccount'] is Map) {
      cloudAccount = CloudAccount.fromJson(
        Map<String, dynamic>.from(map['cloudAccount'] as Map),
      );
    }
    if (map['backupHistory'] is List) {
      backupHistory
        ..clear()
        ..addAll(
          (map['backupHistory'] as List).map(
            (e) => BackupSnapshotMeta.fromJson(e as Map<String, dynamic>),
          ),
        );
    }
  }

  void _scheduleSave() {
    if (_saveScheduled) return;
    _saveScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 500), () async {
      _saveScheduled = false;
      await persistNow();
    });
  }

  Future<void> persistNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final state = {
        'settings': downloadEngine.settings.toJson(),
        'downloads': downloadEngine.tasks.map((t) => t.toJson()).toList(),
        'torrents': torrentEngine.torrents.map((t) => t.toJson()).toList(),
        'adBlock': adBlockEngine.toJson(),
        'bookmarks': bookmarks.map((b) => b.toJson()).toList(),
        'cloudAccount': cloudAccount.toJson(includeSecrets: true),
        'backupHistory':
            backupHistory.take(10).map((b) => b.toJson()).toList(),
      };
      await prefs.setString(_storageKey, jsonEncode(state));
    } catch (_) {}
  }

  // --- Theme & Settings ---
  void setThemePreference(AppThemePreference pref) {
    settings.themePreference = pref;
    downloadEngine.updateSettings(settings);
    _scheduleSave();
  }

  void cycleTheme() {
    final next = switch (settings.themePreference) {
      AppThemePreference.system => AppThemePreference.dark,
      AppThemePreference.dark => AppThemePreference.light,
      AppThemePreference.light => AppThemePreference.system,
    };
    setThemePreference(next);
  }

  void updateSettings(void Function(DownloadSettings s) mutator) {
    mutator(settings);
    adBlockEngine.enabled = settings.adBlockEnabled;
    adBlockEngine.strictMode = settings.adBlockStrictMode;
    adBlockEngine.cosmeticFiltering = settings.cosmeticFiltering;
    adBlockEngine.blockPopups = settings.blockPopups;
    adBlockEngine.blockTrackers = settings.blockTrackers;
    torrentEngine.dhtEnabled = settings.torrentDhtEnabled;
    torrentEngine.uploadLimitKbps = settings.torrentUploadLimitKbps;
    torrentEngine.maxSeedRatio = settings.torrentMaxSeedRatio;
    downloadEngine.updateSettings(settings);
    _scheduleSave();
  }

  // --- Clipboard Auto-Detect ---
  Future<void> checkClipboard() async {
    if (!settings.clipboardAutoDetect) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final candidate = BatchUrlGrabber.detectClipboardLink(data?.text);
      if (candidate != null && candidate != _dismissedClipboardUrl) {
        clipboardCandidateUrl = candidate;
        notifyListeners();
      }
    } catch (_) {}
  }

  void dismissClipboardCandidate() {
    _dismissedClipboardUrl = clipboardCandidateUrl;
    clipboardCandidateUrl = null;
    notifyListeners();
  }

  // --- Bookmarks & Browser Tabs ---
  void addBookmark({
    required String title,
    required String url,
    String folder = 'General',
  }) {
    final existingIdx = bookmarks.indexWhere((b) => b.url == url);
    if (existingIdx != -1) {
      bookmarks[existingIdx]
        ..title = title
        ..folder = folder;
    } else {
      bookmarks.insert(
        0,
        BookmarkItem(
          id: 'bm_${DateTime.now().millisecondsSinceEpoch}',
          title: title.trim().isEmpty ? url : title.trim(),
          url: url.trim(),
          folder: folder.trim().isEmpty ? 'General' : folder.trim(),
        ),
      );
    }
    notifyListeners();
    _scheduleSave();
  }

  void removeBookmark(String id) {
    bookmarks.removeWhere((b) => b.id == id);
    notifyListeners();
    _scheduleSave();
  }

  bool isBookmarked(String url) => bookmarks.any((b) => b.url == url);

  void openNewTab({
    String url = 'https://duckduckgo.com',
    bool incognito = false,
  }) {
    browserTabs.add(
      BrowserTabModel(
        id: 'tab_${DateTime.now().millisecondsSinceEpoch}',
        title: incognito ? 'Private Tab' : 'New Tab',
        url: url,
        isIncognito: incognito,
      ),
    );
    activeTabIndex = browserTabs.length - 1;
    notifyListeners();
  }

  void switchTab(int index) {
    if (index < 0 || index >= browserTabs.length) return;
    activeTabIndex = index;
    notifyListeners();
  }

  void closeTab(int index) {
    if (browserTabs.length <= 1) {
      browserTabs[0]
        ..url = 'https://duckduckgo.com'
        ..title = 'Prism Start';
      notifyListeners();
      return;
    }
    browserTabs.removeAt(index);
    if (activeTabIndex >= browserTabs.length) {
      activeTabIndex = browserTabs.length - 1;
    }
    notifyListeners();
  }

  // --- Cloud Account & Backups ---
  void updateCloudAccount(CloudAccount updated) {
    cloudAccount = updated;
    notifyListeners();
    _scheduleSave();
  }

  Future<({BackupSnapshotMeta snapshot, String statusMessage})> createCloudBackup({
    String? passphrase,
  }) async {
    final payload = BackupPayload(
      schemaVersion: BackupService.currentSchemaVersion,
      exportedAt: DateTime.now(),
      accountProfile: cloudAccount.toJson(includeSecrets: false),
      settings: settings,
      adBlockConfig: adBlockEngine.toJson(),
      bookmarks: bookmarks,
      downloads: downloadEngine.tasks,
      torrents: torrentEngine.torrents,
    );

    final encoded = BackupService.encodeSnapshot(
      payload,
      passphrase: settings.encryptBackups ? passphrase : null,
    );

    final message = await BackupService.uploadToCloud(
      account: cloudAccount,
      serializedBackup: encoded.serialized,
    );

    final snapshot = BackupSnapshotMeta(
      id: 'bak_${DateTime.now().millisecondsSinceEpoch}',
      createdAt: DateTime.now(),
      provider: cloudAccount.provider,
      encrypted: encoded.encrypted,
      sizeBytes: utf8.encode(encoded.serialized).length,
      bookmarkCount: bookmarks.length,
      downloadCount: downloadEngine.tasks.length,
      torrentCount: torrentEngine.torrents.length,
      checksumSha256: encoded.checksumSha256,
      payloadJson: encoded.serialized,
    );

    backupHistory.insert(0, snapshot);
    cloudAccount.lastSyncedAt = DateTime.now();
    notifyListeners();
    _scheduleSave();
    return (snapshot: snapshot, statusMessage: message);
  }

  void restoreFromSerializedBackup(
    String serialized, {
    String? passphrase,
    bool mergeMode = true,
  }) {
    final payload = BackupService.decodeSnapshot(
      serialized,
      passphrase: passphrase,
    );

    downloadEngine.settings = payload.settings;
    adBlockEngine.loadFromJson(payload.adBlockConfig);

    if (mergeMode) {
      final existingBmUrls = bookmarks.map((b) => b.url).toSet();
      for (final bm in payload.bookmarks) {
        if (!existingBmUrls.contains(bm.url)) {
          bookmarks.add(bm);
        }
      }
      final existingDlUrls = downloadEngine.tasks.map((d) => d.url).toSet();
      final mergedTasks = List<DownloadTask>.from(downloadEngine.tasks);
      for (final dl in payload.downloads) {
        if (!existingDlUrls.contains(dl.url)) {
          mergedTasks.add(dl);
        }
      }
      downloadEngine.loadTasks(mergedTasks);

      final existingHashes =
          torrentEngine.torrents.map((t) => t.infoHash).toSet();
      final mergedTorrents = List<TorrentTask>.from(torrentEngine.torrents);
      for (final t in payload.torrents) {
        if (!existingHashes.contains(t.infoHash)) {
          mergedTorrents.add(t);
        }
      }
      torrentEngine.loadTorrents(mergedTorrents);
    } else {
      bookmarks
        ..clear()
        ..addAll(payload.bookmarks);
      downloadEngine.loadTasks(payload.downloads);
      torrentEngine.loadTorrents(payload.torrents);
    }

    notifyListeners();
    _scheduleSave();
  }

  @override
  void dispose() {
    downloadEngine.dispose();
    adBlockEngine.dispose();
    mediaSniffer.dispose();
    torrentEngine.dispose();
    super.dispose();
  }
}
