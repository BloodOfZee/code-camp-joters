import '../models/download_models.dart';
import 'download_transport_web.dart'
    if (dart.library.io) 'download_transport_io.dart' as impl;

class ProbeResult {
  const ProbeResult({
    required this.contentLength,
    required this.supportsRange,
    this.fileName,
    this.mimeType,
    this.etag,
  });

  final int contentLength;
  final bool supportsRange;
  final String? fileName;
  final String? mimeType;
  final String? etag;
}

class CancellationToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final fn in List<void Function()>.from(_listeners)) {
      fn();
    }
    _listeners.clear();
  }

  void addListener(void Function() fn) {
    if (_cancelled) {
      fn();
    } else {
      _listeners.add(fn);
    }
  }
}

/// Platform-abstracted multi-part HTTP download transport.
/// Uses real dart:io HttpClient + RandomAccessFile on Android/iOS/Desktop/VM,
/// and an interactive web-safe transport on Flutter Web.
abstract class DownloadTransport {
  factory DownloadTransport() => impl.createDownloadTransport();

  Future<String> resolveSavePath(String fileName, FileCategory category);

  Future<ProbeResult> probe(
    String url, {
    Map<String, String>? headers,
    String? userAgent,
  });

  /// Executes parallel segmented downloading directly into [task.savePath].
  /// Invokes [onProgress] periodically as bytes land and honors [speedLimitKbps]
  /// dynamically via [getEffectiveSpeedLimitKbps].
  Future<void> executeDownload({
    required DownloadTask task,
    required CancellationToken token,
    required int Function() getEffectiveSpeedLimitKbps,
    required String userAgent,
    required int maxRetries,
    required int retryDelaySeconds,
    required void Function() onProgress,
  });

  Future<void> deleteLocalFile(String path);
}
