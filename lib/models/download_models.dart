import 'package:material_ui/material_ui.dart';

enum FileCategory {
  video,
  audio,
  document,
  archive,
  app,
  image,
  torrent,
  other,
}

extension FileCategoryExt on FileCategory {
  String get label {
    switch (this) {
      case FileCategory.video:
        return 'Videos';
      case FileCategory.audio:
        return 'Music';
      case FileCategory.document:
        return 'Documents';
      case FileCategory.archive:
        return 'Archives';
      case FileCategory.app:
        return 'Apps';
      case FileCategory.image:
        return 'Images';
      case FileCategory.torrent:
        return 'Torrents';
      case FileCategory.other:
        return 'Other';
    }
  }

  String get subfolder {
    switch (this) {
      case FileCategory.video:
        return 'Video';
      case FileCategory.audio:
        return 'Audio';
      case FileCategory.document:
        return 'Documents';
      case FileCategory.archive:
        return 'Compressed';
      case FileCategory.app:
        return 'Programs';
      case FileCategory.image:
        return 'Images';
      case FileCategory.torrent:
        return 'Torrents';
      case FileCategory.other:
        return 'General';
    }
  }

  IconData get icon {
    switch (this) {
      case FileCategory.video:
        return Icons.play_circle_fill_rounded;
      case FileCategory.audio:
        return Icons.music_note_rounded;
      case FileCategory.document:
        return Icons.description_rounded;
      case FileCategory.archive:
        return Icons.folder_zip_rounded;
      case FileCategory.app:
        return Icons.android_rounded;
      case FileCategory.image:
        return Icons.image_rounded;
      case FileCategory.torrent:
        return Icons.hub_rounded;
      case FileCategory.other:
        return Icons.insert_drive_file_rounded;
    }
  }

  Color accentColor(bool isDark) {
    switch (this) {
      case FileCategory.video:
        return isDark ? const Color(0xFFFF6B8B) : const Color(0xFFE11D48);
      case FileCategory.audio:
        return isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
      case FileCategory.document:
        return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
      case FileCategory.archive:
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case FileCategory.app:
        return isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      case FileCategory.image:
        return isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488);
      case FileCategory.torrent:
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
      case FileCategory.other:
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    }
  }

  static FileCategory detect(String fileNameOrUrl, {String? mimeType}) {
    final lower = fileNameOrUrl.toLowerCase().split('?').first;
    final mime = (mimeType ?? '').toLowerCase();

    if (lower.endsWith('.torrent') || lower.startsWith('magnet:')) {
      return FileCategory.torrent;
    }
    if (mime.startsWith('video/') ||
        _hasExt(lower, const [
          '.mp4',
          '.mkv',
          '.webm',
          '.mov',
          '.avi',
          '.flv',
          '.m3u8',
          '.mpd',
          '.ts',
          '.m4v',
        ])) {
      return FileCategory.video;
    }
    if (mime.startsWith('audio/') ||
        _hasExt(lower, const [
          '.mp3',
          '.flac',
          '.aac',
          '.wav',
          '.ogg',
          '.m4a',
          '.opus',
        ])) {
      return FileCategory.audio;
    }
    if (mime.startsWith('image/') ||
        _hasExt(lower, const [
          '.jpg',
          '.jpeg',
          '.png',
          '.webp',
          '.gif',
          '.svg',
          '.heic',
          '.avif',
        ])) {
      return FileCategory.image;
    }
    if (_hasExt(lower, const [
      '.zip',
      '.rar',
      '.7z',
      '.tar',
      '.gz',
      '.bz2',
      '.xz',
      '.iso',
    ])) {
      return FileCategory.archive;
    }
    if (_hasExt(lower, const [
      '.apk',
      '.xapk',
      '.apks',
      '.ipa',
      '.exe',
      '.dmg',
      '.deb',
      '.AppImage',
      '.msi',
    ])) {
      return FileCategory.app;
    }
    if (mime.contains('pdf') ||
        mime.contains('document') ||
        _hasExt(lower, const [
          '.pdf',
          '.doc',
          '.docx',
          '.xls',
          '.xlsx',
          '.ppt',
          '.pptx',
          '.epub',
          '.txt',
          '.md',
          '.csv',
          '.json',
        ])) {
      return FileCategory.document;
    }
    return FileCategory.other;
  }

  static bool _hasExt(String path, List<String> exts) {
    for (final ext in exts) {
      if (path.endsWith(ext.toLowerCase())) return true;
    }
    return false;
  }
}

enum DownloadStatus {
  queued,
  probing,
  downloading,
  paused,
  completed,
  failed,
  scheduled,
}

enum SegmentStatus {
  idle,
  active,
  completed,
  failed,
}

class DownloadSegment {
  DownloadSegment({
    required this.index,
    required this.startByte,
    required this.endByte,
    this.downloadedBytes = 0,
    this.status = SegmentStatus.idle,
    this.speedBytesPerSec = 0,
  });

  final int index;
  final int startByte;
  final int endByte; // inclusive; -1 if total length unknown
  int downloadedBytes;
  SegmentStatus status;
  double speedBytesPerSec;

  int get totalBytes => endByte < 0 ? -1 : (endByte - startByte + 1);
  int get currentOffset => startByte + downloadedBytes;

  double get progress {
    if (totalBytes <= 0) return status == SegmentStatus.completed ? 1.0 : 0.0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  bool get isComplete =>
      status == SegmentStatus.completed ||
      (totalBytes > 0 && downloadedBytes >= totalBytes);

  Map<String, dynamic> toJson() => {
        'index': index,
        'startByte': startByte,
        'endByte': endByte,
        'downloadedBytes': downloadedBytes,
        'status': status.name,
      };

  factory DownloadSegment.fromJson(Map<String, dynamic> json) {
    return DownloadSegment(
      index: json['index'] as int? ?? 0,
      startByte: json['startByte'] as int? ?? 0,
      endByte: json['endByte'] as int? ?? -1,
      downloadedBytes: json['downloadedBytes'] as int? ?? 0,
      status: SegmentStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => SegmentStatus.idle,
      ),
    );
  }
}

class DownloadTask {
  DownloadTask({
    required this.id,
    required this.url,
    required this.fileName,
    required this.category,
    this.savePath = '',
    this.mimeType,
    this.totalBytes = -1,
    this.downloadedBytes = 0,
    this.speedBytesPerSec = 0,
    this.status = DownloadStatus.queued,
    this.supportsRange = true,
    this.threadCount = 8,
    List<DownloadSegment>? segments,
    Map<String, String>? headers,
    this.retryCount = 0,
    this.maxRetries = 5,
    this.priority = 0,
    DateTime? createdAt,
    this.completedAt,
    this.errorMessage,
    this.speedLimitKbps = 0,
    this.etag,
    this.scheduledFor,
  })  : segments = segments ?? [],
        headers = headers ?? {},
        createdAt = createdAt ?? DateTime.now();

  final String id;
  final String url;
  String fileName;
  FileCategory category;
  String savePath;
  String? mimeType;
  int totalBytes;
  int downloadedBytes;
  double speedBytesPerSec;
  DownloadStatus status;
  bool supportsRange;
  int threadCount;
  List<DownloadSegment> segments;
  Map<String, String> headers;
  int retryCount;
  int maxRetries;
  int priority;
  final DateTime createdAt;
  DateTime? completedAt;
  String? errorMessage;
  int speedLimitKbps; // 0 = inherit global / unlimited
  String? etag;
  DateTime? scheduledFor;

  double get progress {
    if (status == DownloadStatus.completed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  Duration? get eta {
    if (status != DownloadStatus.downloading ||
        speedBytesPerSec <= 1 ||
        totalBytes <= 0) {
      return null;
    }
    final remaining = totalBytes - downloadedBytes;
    if (remaining <= 0) return Duration.zero;
    return Duration(seconds: (remaining / speedBytesPerSec).ceil());
  }

  List<double> get segmentFractions {
    if (segments.isEmpty) return [progress];
    return segments.map((s) => s.progress).toList();
  }

  int get activeThreadCount =>
      segments.where((s) => s.status == SegmentStatus.active).length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'fileName': fileName,
        'category': category.name,
        'savePath': savePath,
        'mimeType': mimeType,
        'totalBytes': totalBytes,
        'downloadedBytes': downloadedBytes,
        'status': status == DownloadStatus.downloading ||
                status == DownloadStatus.probing
            ? DownloadStatus.paused.name
            : status.name,
        'supportsRange': supportsRange,
        'threadCount': threadCount,
        'segments': segments.map((s) => s.toJson()).toList(),
        'headers': headers,
        'retryCount': retryCount,
        'maxRetries': maxRetries,
        'priority': priority,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'errorMessage': errorMessage,
        'speedLimitKbps': speedLimitKbps,
        'etag': etag,
        'scheduledFor': scheduledFor?.toIso8601String(),
      };

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    return DownloadTask(
      id: json['id'] as String,
      url: json['url'] as String,
      fileName: json['fileName'] as String? ?? 'download.bin',
      category: FileCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => FileCategory.other,
      ),
      savePath: json['savePath'] as String? ?? '',
      mimeType: json['mimeType'] as String?,
      totalBytes: json['totalBytes'] as int? ?? -1,
      downloadedBytes: json['downloadedBytes'] as int? ?? 0,
      status: DownloadStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => DownloadStatus.paused,
      ),
      supportsRange: json['supportsRange'] as bool? ?? true,
      threadCount: json['threadCount'] as int? ?? 8,
      segments: (json['segments'] as List<dynamic>? ?? [])
          .map((e) => DownloadSegment.fromJson(e as Map<String, dynamic>))
          .toList(),
      headers: Map<String, String>.from(
        (json['headers'] as Map<dynamic, dynamic>? ?? {}),
      ),
      retryCount: json['retryCount'] as int? ?? 0,
      maxRetries: json['maxRetries'] as int? ?? 5,
      priority: json['priority'] as int? ?? 0,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'] as String)
          : null,
      errorMessage: json['errorMessage'] as String?,
      speedLimitKbps: json['speedLimitKbps'] as int? ?? 0,
      etag: json['etag'] as String?,
      scheduledFor: json['scheduledFor'] != null
          ? DateTime.tryParse(json['scheduledFor'] as String)
          : null,
    );
  }
}

enum AppThemePreference { system, light, dark }

class DownloadSettings {
  DownloadSettings({
    this.maxConcurrentDownloads = 3,
    this.defaultThreadCount = 8,
    this.globalSpeedLimitKbps = 0,
    this.autoRetryCount = 5,
    this.retryDelaySeconds = 3,
    this.wifiOnly = false,
    this.pauseOnLowBattery = true,
    this.clipboardAutoDetect = true,
    this.schedulerEnabled = false,
    this.scheduleStartHour = 1,
    this.scheduleStartMinute = 0,
    this.scheduleEndHour = 6,
    this.scheduleEndMinute = 0,
    this.themePreference = AppThemePreference.system,
    this.userAgent =
        'Mozilla/5.0 (Linux; Android 15; PrismDM) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
    this.adBlockEnabled = true,
    this.adBlockStrictMode = true,
    this.cosmeticFiltering = true,
    this.blockPopups = true,
    this.blockTrackers = true,
    this.dohEnabled = true,
    this.torrentDhtEnabled = true,
    this.torrentSequentialDefault = false,
    this.torrentUploadLimitKbps = 512,
    this.torrentMaxSeedRatio = 1.5,
    this.autoBackupEnabled = true,
    this.encryptBackups = true,
  });

  int maxConcurrentDownloads;
  int defaultThreadCount;
  int globalSpeedLimitKbps; // 0 = unlimited
  int autoRetryCount;
  int retryDelaySeconds;
  bool wifiOnly;
  bool pauseOnLowBattery;
  bool clipboardAutoDetect;
  bool schedulerEnabled;
  int scheduleStartHour;
  int scheduleStartMinute;
  int scheduleEndHour;
  int scheduleEndMinute;
  AppThemePreference themePreference;
  String userAgent;

  // Browser & AdBlocker settings
  bool adBlockEnabled;
  bool adBlockStrictMode;
  bool cosmeticFiltering;
  bool blockPopups;
  bool blockTrackers;
  bool dohEnabled;

  // Torrent settings
  bool torrentDhtEnabled;
  bool torrentSequentialDefault;
  int torrentUploadLimitKbps;
  double torrentMaxSeedRatio;

  // Cloud Backup settings
  bool autoBackupEnabled;
  bool encryptBackups;

  ThemeMode get themeMode {
    switch (themePreference) {
      case AppThemePreference.system:
        return ThemeMode.system;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
    }
  }

  bool isWithinScheduleWindow(DateTime now) {
    if (!schedulerEnabled) return true;
    final currentMins = now.hour * 60 + now.minute;
    final startMins = scheduleStartHour * 60 + scheduleStartMinute;
    final endMins = scheduleEndHour * 60 + scheduleEndMinute;
    if (startMins <= endMins) {
      return currentMins >= startMins && currentMins < endMins;
    }
    // Overnight window (e.g., 23:00 -> 06:00)
    return currentMins >= startMins || currentMins < endMins;
  }

  Map<String, dynamic> toJson() => {
        'maxConcurrentDownloads': maxConcurrentDownloads,
        'defaultThreadCount': defaultThreadCount,
        'globalSpeedLimitKbps': globalSpeedLimitKbps,
        'autoRetryCount': autoRetryCount,
        'retryDelaySeconds': retryDelaySeconds,
        'wifiOnly': wifiOnly,
        'pauseOnLowBattery': pauseOnLowBattery,
        'clipboardAutoDetect': clipboardAutoDetect,
        'schedulerEnabled': schedulerEnabled,
        'scheduleStartHour': scheduleStartHour,
        'scheduleStartMinute': scheduleStartMinute,
        'scheduleEndHour': scheduleEndHour,
        'scheduleEndMinute': scheduleEndMinute,
        'themePreference': themePreference.name,
        'userAgent': userAgent,
        'adBlockEnabled': adBlockEnabled,
        'adBlockStrictMode': adBlockStrictMode,
        'cosmeticFiltering': cosmeticFiltering,
        'blockPopups': blockPopups,
        'blockTrackers': blockTrackers,
        'dohEnabled': dohEnabled,
        'torrentDhtEnabled': torrentDhtEnabled,
        'torrentSequentialDefault': torrentSequentialDefault,
        'torrentUploadLimitKbps': torrentUploadLimitKbps,
        'torrentMaxSeedRatio': torrentMaxSeedRatio,
        'autoBackupEnabled': autoBackupEnabled,
        'encryptBackups': encryptBackups,
      };

  factory DownloadSettings.fromJson(Map<String, dynamic> json) {
    return DownloadSettings(
      maxConcurrentDownloads: json['maxConcurrentDownloads'] as int? ?? 3,
      defaultThreadCount: json['defaultThreadCount'] as int? ?? 8,
      globalSpeedLimitKbps: json['globalSpeedLimitKbps'] as int? ?? 0,
      autoRetryCount: json['autoRetryCount'] as int? ?? 5,
      retryDelaySeconds: json['retryDelaySeconds'] as int? ?? 3,
      wifiOnly: json['wifiOnly'] as bool? ?? false,
      pauseOnLowBattery: json['pauseOnLowBattery'] as bool? ?? true,
      clipboardAutoDetect: json['clipboardAutoDetect'] as bool? ?? true,
      schedulerEnabled: json['schedulerEnabled'] as bool? ?? false,
      scheduleStartHour: json['scheduleStartHour'] as int? ?? 1,
      scheduleStartMinute: json['scheduleStartMinute'] as int? ?? 0,
      scheduleEndHour: json['scheduleEndHour'] as int? ?? 6,
      scheduleEndMinute: json['scheduleEndMinute'] as int? ?? 0,
      themePreference: AppThemePreference.values.firstWhere(
        (e) => e.name == json['themePreference'],
        orElse: () => AppThemePreference.system,
      ),
      userAgent: json['userAgent'] as String? ??
          'Mozilla/5.0 (Linux; Android 15; PrismDM) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
      adBlockEnabled: json['adBlockEnabled'] as bool? ?? true,
      adBlockStrictMode: json['adBlockStrictMode'] as bool? ?? true,
      cosmeticFiltering: json['cosmeticFiltering'] as bool? ?? true,
      blockPopups: json['blockPopups'] as bool? ?? true,
      blockTrackers: json['blockTrackers'] as bool? ?? true,
      dohEnabled: json['dohEnabled'] as bool? ?? true,
      torrentDhtEnabled: json['torrentDhtEnabled'] as bool? ?? true,
      torrentSequentialDefault:
          json['torrentSequentialDefault'] as bool? ?? false,
      torrentUploadLimitKbps: json['torrentUploadLimitKbps'] as int? ?? 512,
      torrentMaxSeedRatio:
          (json['torrentMaxSeedRatio'] as num?)?.toDouble() ?? 1.5,
      autoBackupEnabled: json['autoBackupEnabled'] as bool? ?? true,
      encryptBackups: json['encryptBackups'] as bool? ?? true,
    );
  }
}

/// Extracts a clean filename from a URL or Content-Disposition header.
String deriveFileName(String url, {String? contentDisposition}) {
  if (contentDisposition != null && contentDisposition.isNotEmpty) {
    final utf8Match = RegExp(r"filename\*=UTF-8''([^;\r\n]+)",
            caseSensitive: false)
        .firstMatch(contentDisposition);
    if (utf8Match != null) {
      return Uri.decodeComponent(utf8Match.group(1)!.trim());
    }
    final plainMatch = RegExp(r'filename="?([^";\r\n]+)"?',
            caseSensitive: false)
        .firstMatch(contentDisposition);
    if (plainMatch != null) {
      return plainMatch.group(1)!.trim();
    }
  }

  final uri = Uri.tryParse(url);
  if (uri != null && uri.pathSegments.isNotEmpty) {
    final last = uri.pathSegments.lastWhere(
      (s) => s.trim().isNotEmpty,
      orElse: () => '',
    );
    if (last.isNotEmpty) {
      return Uri.decodeComponent(last);
    }
  }
  return 'download_${DateTime.now().millisecondsSinceEpoch}.bin';
}
