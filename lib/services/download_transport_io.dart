import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:path_provider/path_provider.dart';

import '../models/download_models.dart';
import 'download_transport.dart';

DownloadTransport createDownloadTransport() => IoDownloadTransport();

/// Native dart:io multi-part HTTP/HTTPS Range download engine.
/// Supports up to 32 parallel connections writing directly to exact byte offsets
/// in a RandomAccessFile for zero-copy assembly and instant pause/resume.
class IoDownloadTransport implements DownloadTransport {
  @override
  Future<String> resolveSavePath(String fileName, FileCategory category) async {
    Directory baseDir;
    try {
      baseDir = await getApplicationDocumentsDirectory();
    } catch (_) {
      baseDir = Directory.systemTemp;
    }
    final sanitized = fileName.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
    final folder = Directory(
      '${baseDir.path}${Platform.pathSeparator}PrismDM${Platform.pathSeparator}${category.subfolder}',
    );
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return '${folder.path}${Platform.pathSeparator}$sanitized';
  }

  @override
  Future<ProbeResult> probe(
    String url, {
    Map<String, String>? headers,
    String? userAgent,
  }) async {
    final uri = Uri.parse(url);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = userAgent;

    try {
      // Try HEAD first
      final headReq = await client.headUrl(uri);
      headers?.forEach((k, v) => headReq.headers.set(k, v));
      final headRes = await headReq.close();
      await headRes.drain<void>();

      int contentLength = headRes.contentLength;
      final acceptRanges =
          headRes.headers.value(HttpHeaders.acceptRangesHeader) ?? '';
      bool supportsRange = acceptRanges.toLowerCase().contains('bytes');
      final contentDisposition = headRes.headers.value('content-disposition');
      final mimeType = headRes.headers.contentType?.mimeType;
      final etag = headRes.headers.value(HttpHeaders.etagHeader);

      // If HEAD didn't give length or range support, probe with bytes=0-0
      if (contentLength <= 0 || !supportsRange) {
        final rangeReq = await client.getUrl(uri);
        headers?.forEach((k, v) => rangeReq.headers.set(k, v));
        rangeReq.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
        final rangeRes = await rangeReq.close();
        await rangeRes.drain<void>();

        if (rangeRes.statusCode == HttpStatus.partialContent) {
          supportsRange = true;
          final cr = rangeRes.headers.value(HttpHeaders.contentRangeHeader);
          if (cr != null) {
            final match = RegExp(r'/(\d+)$').firstMatch(cr);
            if (match != null) {
              contentLength = int.tryParse(match.group(1)!) ?? contentLength;
            }
          }
        } else if (rangeRes.contentLength > 0 && contentLength <= 0) {
          contentLength = rangeRes.contentLength;
        }
      }

      return ProbeResult(
        contentLength: contentLength,
        supportsRange: supportsRange && contentLength > 0,
        fileName: contentDisposition != null
            ? deriveFileName(url, contentDisposition: contentDisposition)
            : null,
        mimeType: mimeType,
        etag: etag,
      );
    } finally {
      client.close(force: true);
    }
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
    if (task.savePath.isEmpty) {
      task.savePath = await resolveSavePath(task.fileName, task.category);
    }

    final file = File(task.savePath);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    // Build segment plan if none exists yet (preserves existing segments on resume)
    if (task.segments.isEmpty) {
      if (task.supportsRange && task.totalBytes > 0) {
        final effectiveThreads = task.totalBytes < 256 * 1024
            ? 1
            : task.threadCount.clamp(1, 32);
        final chunkSize = (task.totalBytes / effectiveThreads).ceil();
        for (int i = 0; i < effectiveThreads; i++) {
          final start = i * chunkSize;
          if (start >= task.totalBytes) break;
          final end = math.min(start + chunkSize - 1, task.totalBytes - 1);
          task.segments.add(
            DownloadSegment(index: i, startByte: start, endByte: end),
          );
        }
      } else {
        task.segments.add(
          DownloadSegment(
            index: 0,
            startByte: 0,
            endByte: task.totalBytes > 0 ? task.totalBytes - 1 : -1,
          ),
        );
      }
    }

    // Open file in append/write-preserving mode so resumed segments keep prior bytes
    final raf = await file.open(
      mode: await file.exists() ? FileMode.writeOnlyAppend : FileMode.writeOnly,
    );
    if (task.totalBytes > 0 && await file.length() < task.totalBytes) {
      await raf.truncate(task.totalBytes);
    }

    // Serialize RandomAccessFile seek+write calls safely across parallel isolates/futures
    Future<void> writeChain = Future.value();
    Future<void> writeAt(int offset, List<int> bytes) {
      writeChain = writeChain.then((_) async {
        await raf.setPosition(offset);
        await raf.writeFrom(bytes);
      });
      return writeChain;
    }

    // Periodic speed calculation ticker
    int lastTotalBytes = task.downloadedBytes;
    DateTime lastTick = DateTime.now();
    final ticker = Timer.periodic(const Duration(milliseconds: 350), (_) {
      final now = DateTime.now();
      final elapsedSec = now.difference(lastTick).inMilliseconds / 1000.0;
      if (elapsedSec > 0) {
        final currentTotal = task.segments.fold<int>(
          0,
          (sum, s) => sum + s.downloadedBytes,
        );
        task.downloadedBytes = currentTotal;
        final delta = math.max(0, currentTotal - lastTotalBytes);
        task.speedBytesPerSec = (task.speedBytesPerSec * 0.45) +
            ((delta / elapsedSec) * 0.55);
        lastTotalBytes = currentTotal;
        lastTick = now;
        onProgress();
      }
    });

    // Shared token bucket for global / per-task bandwidth throttling
    final limiter = _BandwidthLimiter(getEffectiveSpeedLimitKbps);

    try {
      final pending = task.segments.where((s) => !s.isComplete).toList();
      await Future.wait(
        pending.map(
          (segment) => _downloadSegmentWithRetry(
            task: task,
            segment: segment,
            token: token,
            userAgent: userAgent,
            maxRetries: maxRetries,
            retryDelaySeconds: retryDelaySeconds,
            writeAt: writeAt,
            limiter: limiter,
          ),
        ),
      );

      await writeChain;
      await raf.flush();
      task.downloadedBytes = task.segments.fold<int>(
        0,
        (sum, s) => sum + s.downloadedBytes,
      );
      if (task.totalBytes <= 0 && !token.isCancelled) {
        task.totalBytes = task.downloadedBytes;
      }
      onProgress();
    } finally {
      ticker.cancel();
      await writeChain.catchError((_) {});
      await raf.close();
    }
  }

  Future<void> _downloadSegmentWithRetry({
    required DownloadTask task,
    required DownloadSegment segment,
    required CancellationToken token,
    required String userAgent,
    required int maxRetries,
    required int retryDelaySeconds,
    required Future<void> Function(int offset, List<int> bytes) writeAt,
    required _BandwidthLimiter limiter,
  }) async {
    int attempt = 0;
    while (!token.isCancelled && !segment.isComplete) {
      segment.status = SegmentStatus.active;
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20)
        ..userAgent = userAgent;
      token.addListener(() => client.close(force: true));

      try {
        final req = await client.getUrl(Uri.parse(task.url));
        task.headers.forEach((k, v) => req.headers.set(k, v));

        final startPos = segment.currentOffset;
        if (task.supportsRange && segment.endByte >= 0) {
          req.headers.set(
            HttpHeaders.rangeHeader,
            'bytes=$startPos-${segment.endByte}',
          );
        }

        final res = await req.close();
        if (res.statusCode != HttpStatus.ok &&
            res.statusCode != HttpStatus.partialContent) {
          throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(task.url));
        }

        // If server ignored Range and sent 200 OK on a single-segment restart
        if (res.statusCode == HttpStatus.ok && segment.downloadedBytes > 0) {
          segment.downloadedBytes = 0;
        }

        await for (final chunk in res) {
          if (token.isCancelled) {
            segment.status = SegmentStatus.idle;
            return;
          }
          await limiter.consume(chunk.length, token);
          if (token.isCancelled) {
            segment.status = SegmentStatus.idle;
            return;
          }

          final writeOffset = segment.currentOffset;
          // Clamp chunk if server sent extra bytes beyond segment.endByte
          List<int> slice = chunk;
          if (segment.endByte >= 0) {
            final remaining = segment.endByte - writeOffset + 1;
            if (remaining <= 0) break;
            if (slice.length > remaining) {
              slice = slice.sublist(0, remaining);
            }
          }

          await writeAt(writeOffset, slice);
          segment.downloadedBytes += slice.length;
        }

        if (!token.isCancelled) {
          segment.status = SegmentStatus.completed;
        }
        return;
      } catch (e) {
        if (token.isCancelled) {
          segment.status = SegmentStatus.idle;
          return;
        }
        attempt++;
        task.retryCount = math.max(task.retryCount, attempt);
        if (attempt > maxRetries) {
          segment.status = SegmentStatus.failed;
          rethrow;
        }
        final backoff = Duration(
          seconds: math.min(30, retryDelaySeconds * (1 << (attempt - 1))),
        );
        await Future<void>.delayed(backoff);
      } finally {
        client.close(force: true);
      }
    }
  }

  @override
  Future<void> deleteLocalFile(String path) async {
    if (path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

class _BandwidthLimiter {
  _BandwidthLimiter(this.getLimitKbps);

  final int Function() getLimitKbps;
  int _bytesInWindow = 0;
  DateTime _windowStart = DateTime.now();

  Future<void> consume(int byteCount, CancellationToken token) async {
    final limitKbps = getLimitKbps();
    if (limitKbps <= 0) return;

    final maxBytesPerSec = limitKbps * 1024;
    _bytesInWindow += byteCount;
    final elapsedMs = DateTime.now().difference(_windowStart).inMilliseconds;

    if (elapsedMs >= 1000) {
      _windowStart = DateTime.now();
      _bytesInWindow = byteCount;
      return;
    }

    if (_bytesInWindow > maxBytesPerSec) {
      final waitMs = 1000 - elapsedMs;
      if (waitMs > 0 && !token.isCancelled) {
        await Future<void>.delayed(Duration(milliseconds: waitMs));
      }
      _windowStart = DateTime.now();
      _bytesInWindow = 0;
    }
  }
}
