import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/download_models.dart';
import 'download_transport.dart';

/// Expands 1DM+-style batch URL wildcard patterns such as:
///   https://cdn.example.com/episode_[01-12].mp4
///   https://cdn.example.com/archive_[a-d].zip
class BatchUrlGrabber {
  static final _numPattern = RegExp(r'\[(\d+)-(\d+)\]');
  static final _alphaPattern = RegExp(r'\[([a-zA-Z])-([a-zA-Z])\]');
  static final _urlExtract = RegExp(
    r'(https?://[^\s<>"]+|magnet:\?xt=urn:btih:[^\s<>"]+)',
    caseSensitive: false,
  );

  static List<String> expandPattern(String input, {int maxUrls = 200}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return [];

    final numMatch = _numPattern.firstMatch(trimmed);
    if (numMatch != null) {
      final startStr = numMatch.group(1)!;
      final endStr = numMatch.group(2)!;
      final start = int.tryParse(startStr) ?? 0;
      final end = int.tryParse(endStr) ?? 0;
      final padWidth = startStr.length;
      final step = start <= end ? 1 : -1;
      final results = <String>[];
      for (int i = start;
          step > 0 ? i <= end : i >= end;
          i += step) {
        if (results.length >= maxUrls) break;
        final formatted = i.toString().padLeft(padWidth, '0');
        results.add(
          trimmed.replaceRange(numMatch.start, numMatch.end, formatted),
        );
      }
      return results;
    }

    final alphaMatch = _alphaPattern.firstMatch(trimmed);
    if (alphaMatch != null) {
      final startCode = alphaMatch.group(1)!.codeUnitAt(0);
      final endCode = alphaMatch.group(2)!.codeUnitAt(0);
      final step = startCode <= endCode ? 1 : -1;
      final results = <String>[];
      for (int c = startCode;
          step > 0 ? c <= endCode : c >= endCode;
          c += step) {
        if (results.length >= maxUrls) break;
        results.add(
          trimmed.replaceRange(
            alphaMatch.start,
            alphaMatch.end,
            String.fromCharCode(c),
          ),
        );
      }
      return results;
    }

    return [trimmed];
  }

  /// Parses multi-line text or pasted web text into unique downloadable URLs.
  static List<String> parseBatchInput(String rawText) {
    final seen = <String>{};
    final out = <String>[];
    for (final line in rawText.split(RegExp(r'[\r\n]+'))) {
      final clean = line.trim();
      if (clean.isEmpty) continue;
      if (_numPattern.hasMatch(clean) || _alphaPattern.hasMatch(clean)) {
        for (final expanded in expandPattern(clean)) {
          if (seen.add(expanded)) out.add(expanded);
        }
      } else {
        final matches = _urlExtract.allMatches(clean);
        for (final m in matches) {
          final url = m.group(0)!;
          if (seen.add(url)) out.add(url);
        }
      }
    }
    return out;
  }

  /// Detects if a clipboard string is a downloadable direct URL or magnet link.
  static String? detectClipboardLink(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final trimmed = text.trim();
    if (trimmed.startsWith('magnet:?xt=urn:btih:')) return trimmed;
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return trimmed;
    }
    return null;
  }
}

/// Core 1DM+-class multi-part download manager engine with queue scheduling,
/// concurrency limits, speed history telemetry, and per-task/global throttling.
class DownloadEngine extends ChangeNotifier {
  DownloadEngine({
    DownloadTransport? transport,
    DownloadSettings? settings,
    this.onPersistRequested,
  })  : _transport = transport ?? DownloadTransport(),
        settings = settings ?? DownloadSettings() {
    _schedulerTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _onTick(),
    );
  }

  final DownloadTransport _transport;
  DownloadSettings settings;
  final VoidCallback? onPersistRequested;

  final List<DownloadTask> _tasks = [];
  final Map<String, CancellationToken> _activeTokens = {};
  final List<double> _speedHistory = List<double>.filled(36, 0, growable: true);
  Timer? _schedulerTimer;
  int _idCounter = 1;

  List<DownloadTask> get tasks => List.unmodifiable(_tasks);
  List<double> get speedHistory => List.unmodifiable(_speedHistory);

  List<DownloadTask> get activeTasks => _tasks
      .where(
        (t) =>
            t.status == DownloadStatus.downloading ||
            t.status == DownloadStatus.probing,
      )
      .toList();

  List<DownloadTask> get queuedTasks => _tasks
      .where(
        (t) =>
            t.status == DownloadStatus.queued ||
            t.status == DownloadStatus.scheduled,
      )
      .toList();

  List<DownloadTask> get completedTasks =>
      _tasks.where((t) => t.status == DownloadStatus.completed).toList();

  double get totalSpeedBytesPerSec => activeTasks.fold<double>(
        0,
        (sum, t) => sum + t.speedBytesPerSec,
      );

  int get totalCompletedBytes => completedTasks.fold<int>(
        0,
        (sum, t) => sum + math.max(0, t.totalBytes),
      );

  void loadTasks(List<DownloadTask> loaded) {
    _tasks
      ..clear()
      ..addAll(loaded);
    notifyListeners();
  }

  void updateSettings(DownloadSettings updated) {
    settings = updated;
    notifyListeners();
    onPersistRequested?.call();
    _processQueue();
  }

  /// Adds a new HTTP/HTTPS download task and optionally starts or schedules it.
  Future<DownloadTask> enqueue({
    required String url,
    String? fileName,
    FileCategory? category,
    int? threadCount,
    int speedLimitKbps = 0,
    Map<String, String>? headers,
    bool startImmediately = true,
    bool scheduleForWindow = false,
  }) async {
    final resolvedName =
        (fileName != null && fileName.trim().isNotEmpty)
            ? fileName.trim()
            : deriveFileName(url);
    final resolvedCategory = category ?? FileCategoryExt.detect(resolvedName);
    final savePath =
        await _transport.resolveSavePath(resolvedName, resolvedCategory);

    final task = DownloadTask(
      id: 'dl_${DateTime.now().millisecondsSinceEpoch}_${_idCounter++}',
      url: url.trim(),
      fileName: resolvedName,
      category: resolvedCategory,
      savePath: savePath,
      threadCount: (threadCount ?? settings.defaultThreadCount).clamp(1, 32),
      speedLimitKbps: speedLimitKbps,
      headers: headers,
      maxRetries: settings.autoRetryCount,
      status: scheduleForWindow
          ? DownloadStatus.scheduled
          : (startImmediately ? DownloadStatus.queued : DownloadStatus.paused),
    );

    _tasks.insert(0, task);
    notifyListeners();
    onPersistRequested?.call();

    if (startImmediately && !scheduleForWindow) {
      _processQueue();
    }
    return task;
  }

  Future<List<DownloadTask>> enqueueBatch(
    List<String> urls, {
    int? threadCount,
    bool scheduleForWindow = false,
  }) async {
    final created = <DownloadTask>[];
    for (final url in urls) {
      created.add(
        await enqueue(
          url: url,
          threadCount: threadCount,
          startImmediately: !scheduleForWindow,
          scheduleForWindow: scheduleForWindow,
        ),
      );
    }
    return created;
  }

  Future<void> pauseTask(String id) async {
    final task = _findTask(id);
    if (task == null) return;
    _activeTokens.remove(id)?.cancel();
    task.status = DownloadStatus.paused;
    task.speedBytesPerSec = 0;
    for (final seg in task.segments) {
      if (seg.status == SegmentStatus.active) {
        seg.status = SegmentStatus.idle;
      }
    }
    notifyListeners();
    onPersistRequested?.call();
    _processQueue();
  }

  Future<void> resumeTask(String id) async {
    final task = _findTask(id);
    if (task == null) return;
    if (task.status == DownloadStatus.completed ||
        task.status == DownloadStatus.downloading) {
      return;
    }
    task.errorMessage = null;
    task.retryCount = 0;
    task.status = DownloadStatus.queued;
    notifyListeners();
    onPersistRequested?.call();
    _processQueue();
  }

  Future<void> pauseAll() async {
    for (final task in List<DownloadTask>.from(_tasks)) {
      if (task.status == DownloadStatus.downloading ||
          task.status == DownloadStatus.probing ||
          task.status == DownloadStatus.queued) {
        _activeTokens.remove(task.id)?.cancel();
        task.status = DownloadStatus.paused;
        task.speedBytesPerSec = 0;
      }
    }
    notifyListeners();
    onPersistRequested?.call();
  }

  Future<void> resumeAll() async {
    for (final task in _tasks) {
      if (task.status == DownloadStatus.paused ||
          task.status == DownloadStatus.failed) {
        task.errorMessage = null;
        task.status = DownloadStatus.queued;
      }
    }
    notifyListeners();
    onPersistRequested?.call();
    _processQueue();
  }

  Future<void> removeTask(String id, {bool deleteFile = false}) async {
    _activeTokens.remove(id)?.cancel();
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final removed = _tasks.removeAt(idx);
    if (deleteFile && removed.savePath.isNotEmpty) {
      try {
        await _transport.deleteLocalFile(removed.savePath);
      } catch (_) {}
    }
    notifyListeners();
    onPersistRequested?.call();
    _processQueue();
  }

  void setTaskPriority(String id, int delta) {
    final idx = _tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _tasks[idx].priority += delta;
    notifyListeners();
    onPersistRequested?.call();
  }

  void setTaskSpeedLimit(String id, int kbps) {
    final task = _findTask(id);
    if (task == null) return;
    task.speedLimitKbps = kbps;
    notifyListeners();
    onPersistRequested?.call();
  }

  void renameTask(String id, String newName) {
    final task = _findTask(id);
    if (task == null || newName.trim().isEmpty) return;
    task.fileName = newName.trim();
    task.category = FileCategoryExt.detect(task.fileName, mimeType: task.mimeType);
    notifyListeners();
    onPersistRequested?.call();
  }

  void _onTick() {
    // Record aggregate speed telemetry for the Liquid Glass throughput sparkline
    _speedHistory.add(totalSpeedBytesPerSec);
    if (_speedHistory.length > 36) {
      _speedHistory.removeAt(0);
    }

    // Enforce download scheduler window
    if (settings.schedulerEnabled) {
      final inWindow = settings.isWithinScheduleWindow(DateTime.now());
      if (inWindow) {
        bool promoted = false;
        for (final t in _tasks) {
          if (t.status == DownloadStatus.scheduled) {
            t.status = DownloadStatus.queued;
            promoted = true;
          }
        }
        if (promoted) _processQueue();
      } else {
        // Pause active downloads outside scheduled window
        for (final t in activeTasks) {
          _activeTokens.remove(t.id)?.cancel();
          t.status = DownloadStatus.scheduled;
          t.speedBytesPerSec = 0;
        }
      }
    }

    if (activeTasks.isNotEmpty) {
      notifyListeners();
    }
  }

  void _processQueue() {
    if (settings.schedulerEnabled &&
        !settings.isWithinScheduleWindow(DateTime.now())) {
      return;
    }

    final availableSlots =
        settings.maxConcurrentDownloads - activeTasks.length;
    if (availableSlots <= 0) return;

    final candidates = _tasks
        .where((t) => t.status == DownloadStatus.queued)
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));

    for (final task in candidates.take(availableSlots)) {
      _startTask(task);
    }
  }

  int _effectiveSpeedLimitKbps(DownloadTask task) {
    final taskLimit = task.speedLimitKbps;
    final global = settings.globalSpeedLimitKbps;
    final activeCount = math.max(1, activeTasks.length);
    final perActiveGlobal = global > 0 ? (global / activeCount).round() : 0;

    if (taskLimit > 0 && perActiveGlobal > 0) {
      return math.min(taskLimit, perActiveGlobal);
    }
    return taskLimit > 0 ? taskLimit : perActiveGlobal;
  }

  Future<void> _startTask(DownloadTask task) async {
    if (_activeTokens.containsKey(task.id)) return;
    final token = CancellationToken();
    _activeTokens[task.id] = token;

    task.status = DownloadStatus.probing;
    task.errorMessage = null;
    notifyListeners();

    try {
      // Only probe if we don't already have metadata from a previous session
      if (task.totalBytes <= 0 && task.segments.isEmpty) {
        final probe = await _transport.probe(
          task.url,
          headers: task.headers,
          userAgent: settings.userAgent,
        );
        if (token.isCancelled) return;
        task.totalBytes = probe.contentLength;
        task.supportsRange = probe.supportsRange;
        if (probe.mimeType != null) task.mimeType = probe.mimeType;
        if (probe.etag != null) task.etag = probe.etag;
        if (probe.fileName != null &&
            probe.fileName!.isNotEmpty &&
            task.fileName.startsWith('download_')) {
          task.fileName = probe.fileName!;
          task.category = FileCategoryExt.detect(
            task.fileName,
            mimeType: task.mimeType,
          );
          task.savePath =
              await _transport.resolveSavePath(task.fileName, task.category);
        }
      }

      if (token.isCancelled) return;
      task.status = DownloadStatus.downloading;
      notifyListeners();

      await _transport.executeDownload(
        task: task,
        token: token,
        getEffectiveSpeedLimitKbps: () => _effectiveSpeedLimitKbps(task),
        userAgent: settings.userAgent,
        maxRetries: task.maxRetries,
        retryDelaySeconds: settings.retryDelaySeconds,
        onProgress: notifyListeners,
      );

      if (!token.isCancelled) {
        task.status = DownloadStatus.completed;
        task.speedBytesPerSec = 0;
        task.completedAt = DateTime.now();
        if (task.totalBytes > 0) {
          task.downloadedBytes = task.totalBytes;
        }
        onPersistRequested?.call();
      }
    } catch (e) {
      if (!token.isCancelled) {
        task.status = DownloadStatus.failed;
        task.speedBytesPerSec = 0;
        task.errorMessage = e.toString().replaceFirst('Exception: ', '');
        onPersistRequested?.call();
      }
    } finally {
      _activeTokens.remove(task.id);
      notifyListeners();
      _processQueue();
    }
  }

  DownloadTask? _findTask(String id) {
    for (final t in _tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  void dispose() {
    _schedulerTimer?.cancel();
    for (final token in _activeTokens.values) {
      token.cancel();
    }
    _activeTokens.clear();
    super.dispose();
  }
}
