import 'dart:async';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../models/download_models.dart';
import 'download_transport.dart';

DownloadTransport createDownloadTransport() => WebDownloadTransport();

/// Flutter Web fallback transport so the full PrismDM UI and multi-segment
/// engine can be tested and previewed interactively in Chrome.
class WebDownloadTransport implements DownloadTransport {
  final _rand = math.Random();

  @override
  Future<String> resolveSavePath(String fileName, FileCategory category) async {
    return '/PrismDM/${category.subfolder}/$fileName';
  }

  @override
  Future<ProbeResult> probe(
    String url, {
    Map<String, String>? headers,
    String? userAgent,
  }) async {
    try {
      final res = await http
          .head(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 4));
      final len = int.tryParse(res.headers['content-length'] ?? '') ?? 0;
      if (len > 0) {
        return ProbeResult(
          contentLength: len,
          supportsRange: (res.headers['accept-ranges'] ?? '')
              .toLowerCase()
              .contains('bytes'),
          mimeType: res.headers['content-type'],
          etag: res.headers['etag'],
        );
      }
    } catch (_) {
      // Browser CORS blocks HEAD on arbitrary external domains; fall back gracefully.
    }
    // Provide a realistic simulated payload size for interactive web preview
    final sizeMb = 48 + _rand.nextInt(320);
    return ProbeResult(
      contentLength: sizeMb * 1024 * 1024,
      supportsRange: true,
    );
  }

  @override
  Future<void> executeDownload({
    required DownloadTask task,
    required CancellationToken token,
    required int Function() getEffectiveSpeedLimitKbps,
    required String userAgent,
    required int maxRetries,
    required int retryDelaySeconds,
    required void Function() onProgress,
  }) async {
    if (task.totalBytes <= 0) {
      task.totalBytes = 128 * 1024 * 1024;
    }
    if (task.segments.isEmpty) {
      final threads = task.threadCount.clamp(1, 16);
      final chunk = (task.totalBytes / threads).ceil();
      for (int i = 0; i < threads; i++) {
        final start = i * chunk;
        if (start >= task.totalBytes) break;
        final end = math.min(start + chunk - 1, task.totalBytes - 1);
        task.segments.add(
          DownloadSegment(index: i, startByte: start, endByte: end),
        );
      }
    }

    while (!token.isCancelled && task.segments.any((s) => !s.isComplete)) {
      final limitKbps = getEffectiveSpeedLimitKbps();
      final totalBytesPerTick = limitKbps > 0
          ? (limitKbps * 1024 * 0.25).round()
          : (1800000 + _rand.nextInt(1400000)); // ~7–13 MB/s across threads

      final incomplete = task.segments.where((s) => !s.isComplete).toList();
      final perThread =
          math.max(8192, (totalBytesPerTick / incomplete.length).round());

      int tickBytes = 0;
      for (final seg in incomplete) {
        seg.status = SegmentStatus.active;
        final jitter = (perThread * (0.72 + _rand.nextDouble() * 0.56)).round();
        final rem = seg.totalBytes - seg.downloadedBytes;
        final add = math.min(rem, jitter);
        seg.downloadedBytes += add;
        seg.speedBytesPerSec = add * 4.0;
        tickBytes += add;
        if (seg.downloadedBytes >= seg.totalBytes) {
          seg.status = SegmentStatus.completed;
        }
      }

      task.downloadedBytes =
          task.segments.fold<int>(0, (sum, s) => sum + s.downloadedBytes);
      task.speedBytesPerSec = tickBytes * 4.0;
      onProgress();

      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  @override
  Future<void> deleteLocalFile(String path) async {}
}
