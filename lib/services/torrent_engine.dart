import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'bencode.dart';

enum TorrentStatus {
  fetchingMetadata,
  downloading,
  seeding,
  paused,
  completed,
  error,
}

class TorrentFileEntry {
  TorrentFileEntry({
    required this.path,
    required this.length,
    this.downloadedBytes = 0,
    this.selected = true,
  });

  final String path;
  final int length;
  int downloadedBytes;
  bool selected;

  double get progress =>
      length <= 0 ? 1.0 : (downloadedBytes / length).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
        'path': path,
        'length': length,
        'downloadedBytes': downloadedBytes,
        'selected': selected,
      };

  factory TorrentFileEntry.fromJson(Map<String, dynamic> json) {
    return TorrentFileEntry(
      path: json['path'] as String,
      length: json['length'] as int? ?? 0,
      downloadedBytes: json['downloadedBytes'] as int? ?? 0,
      selected: json['selected'] as bool? ?? true,
    );
  }
}

class TorrentTask {
  TorrentTask({
    required this.id,
    required this.infoHash,
    required this.name,
    this.magnetUri,
    this.totalBytes = 0,
    this.downloadedBytes = 0,
    this.uploadedBytes = 0,
    this.downloadSpeed = 0,
    this.uploadSpeed = 0,
    this.seeders = 0,
    this.leechers = 0,
    this.pieceCount = 64,
    this.pieceLength = 262144,
    this.sequentialMode = false,
    this.status = TorrentStatus.downloading,
    List<String>? trackers,
    List<TorrentFileEntry>? files,
    List<bool>? pieceMap,
    this.comment,
    DateTime? createdAt,
  })  : trackers = trackers ?? [],
        files = files ?? [],
        pieceMap = pieceMap ?? List<bool>.filled(math.min(pieceCount, 64), false),
        createdAt = createdAt ?? DateTime.now();

  final String id;
  final String infoHash;
  String name;
  final String? magnetUri;
  int totalBytes;
  int downloadedBytes;
  int uploadedBytes;
  double downloadSpeed;
  double uploadSpeed;
  int seeders;
  int leechers;
  int pieceCount;
  int pieceLength;
  bool sequentialMode;
  TorrentStatus status;
  List<String> trackers;
  List<TorrentFileEntry> files;
  List<bool> pieceMap; // visual 64-block piece availability/completion bitfield
  String? comment;
  final DateTime createdAt;

  int get selectedTotalBytes {
    if (files.isEmpty) return totalBytes;
    return files
        .where((f) => f.selected)
        .fold<int>(0, (sum, f) => sum + f.length);
  }

  double get progress {
    final target = selectedTotalBytes > 0 ? selectedTotalBytes : totalBytes;
    if (status == TorrentStatus.seeding || status == TorrentStatus.completed) {
      return 1.0;
    }
    if (target <= 0) return 0.0;
    return (downloadedBytes / target).clamp(0.0, 1.0);
  }

  double get shareRatio =>
      downloadedBytes <= 0 ? 0.0 : uploadedBytes / downloadedBytes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'infoHash': infoHash,
        'name': name,
        'magnetUri': magnetUri,
        'totalBytes': totalBytes,
        'downloadedBytes': downloadedBytes,
        'uploadedBytes': uploadedBytes,
        'seeders': seeders,
        'leechers': leechers,
        'pieceCount': pieceCount,
        'pieceLength': pieceLength,
        'sequentialMode': sequentialMode,
        'status': status == TorrentStatus.downloading
            ? TorrentStatus.paused.name
            : status.name,
        'trackers': trackers,
        'files': files.map((f) => f.toJson()).toList(),
        'pieceMap': pieceMap,
        'comment': comment,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TorrentTask.fromJson(Map<String, dynamic> json) {
    return TorrentTask(
      id: json['id'] as String,
      infoHash: json['infoHash'] as String,
      name: json['name'] as String,
      magnetUri: json['magnetUri'] as String?,
      totalBytes: json['totalBytes'] as int? ?? 0,
      downloadedBytes: json['downloadedBytes'] as int? ?? 0,
      uploadedBytes: json['uploadedBytes'] as int? ?? 0,
      seeders: json['seeders'] as int? ?? 0,
      leechers: json['leechers'] as int? ?? 0,
      pieceCount: json['pieceCount'] as int? ?? 64,
      pieceLength: json['pieceLength'] as int? ?? 262144,
      sequentialMode: json['sequentialMode'] as bool? ?? false,
      status: TorrentStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => TorrentStatus.paused,
      ),
      trackers: List<String>.from(json['trackers'] as List? ?? []),
      files: (json['files'] as List<dynamic>? ?? [])
          .map((f) => TorrentFileEntry.fromJson(f as Map<String, dynamic>))
          .toList(),
      pieceMap: List<bool>.from(json['pieceMap'] as List? ?? []),
      comment: json['comment'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    );
  }
}

class ParsedMagnet {
  const ParsedMagnet({
    required this.infoHashHex,
    required this.displayName,
    required this.trackers,
    this.exactLength,
    this.webSeeds = const [],
  });

  final String infoHashHex;
  final String displayName;
  final List<String> trackers;
  final int? exactLength;
  final List<String> webSeeds;
}

/// BitTorrent Magnet URI & `.torrent` metainfo parser + swarm session manager.
class TorrentEngine extends ChangeNotifier {
  TorrentEngine({this.onPersistRequested}) {
    _ticker = Timer.periodic(const Duration(milliseconds: 900), (_) => _tick());
  }

  final VoidCallback? onPersistRequested;
  final List<TorrentTask> _torrents = [];
  final _rand = math.Random();
  Timer? _ticker;
  int _idCounter = 1;

  double maxSeedRatio = 1.5;
  int uploadLimitKbps = 512;
  bool dhtEnabled = true;

  List<TorrentTask> get torrents => List.unmodifiable(_torrents);

  double get totalDownloadSpeed => _torrents
      .where((t) => t.status == TorrentStatus.downloading)
      .fold<double>(0, (s, t) => s + t.downloadSpeed);

  double get totalUploadSpeed => _torrents
      .where(
        (t) =>
            t.status == TorrentStatus.downloading ||
            t.status == TorrentStatus.seeding,
      )
      .fold<double>(0, (s, t) => s + t.uploadSpeed);

  void loadTorrents(List<TorrentTask> loaded) {
    _torrents
      ..clear()
      ..addAll(loaded);
    notifyListeners();
  }

  /// Parses a standard BitTorrent magnet URI (supports both 40-char hex and 32-char Base32 btih).
  static ParsedMagnet parseMagnetUri(String magnetUri) {
    final trimmed = magnetUri.trim();
    if (!trimmed.toLowerCase().startsWith('magnet:?')) {
      throw const FormatException('Invalid magnet URI: must start with magnet:?');
    }
    final query = trimmed.substring('magnet:?'.length);
    String? infoHash;
    String? displayName;
    int? exactLength;
    final trackers = <String>[];
    final webSeeds = <String>[];

    for (final part in query.split('&')) {
      final eq = part.indexOf('=');
      if (eq == -1) continue;
      final key = part.substring(0, eq).toLowerCase();
      final val = Uri.decodeComponent(part.substring(eq + 1).replaceAll('+', ' '));
      if (key == 'xt' && val.toLowerCase().startsWith('urn:btih:')) {
        final rawHash = val.substring('urn:btih:'.length).trim();
        if (rawHash.length == 40 && RegExp(r'^[0-9a-fA-F]{40}$').hasMatch(rawHash)) {
          infoHash = rawHash.toLowerCase();
        } else if (rawHash.length == 32) {
          infoHash = _base32ToHex(rawHash);
        }
      } else if (key == 'dn') {
        displayName = val;
      } else if (key == 'tr') {
        if (val.isNotEmpty && !trackers.contains(val)) trackers.add(val);
      } else if (key == 'xl') {
        exactLength = int.tryParse(val);
      } else if (key == 'ws') {
        if (val.isNotEmpty) webSeeds.add(val);
      }
    }

    if (infoHash == null) {
      throw const FormatException('Magnet URI is missing a valid urn:btih info hash');
    }

    return ParsedMagnet(
      infoHashHex: infoHash,
      displayName: (displayName != null && displayName.isNotEmpty)
          ? displayName
          : 'Torrent_${infoHash.substring(0, 8)}',
      trackers: trackers,
      exactLength: exactLength,
      webSeeds: webSeeds,
    );
  }

  /// Parses raw `.torrent` file bytes using the Bencode decoder and computes its SHA-1 info_hash.
  static TorrentTask parseTorrentBytes(Uint8List bytes, {String? id}) {
    final decoded = Bencode.decodeTorrent(bytes);
    final root = decoded.root;
    final info = root['info'] as Map<String, dynamic>;

    final name = Bencode.asString(info['name'], fallback: 'Unnamed Torrent');
    final pieceLength = info['piece length'] as int? ?? 262144;
    final piecesRaw = info['pieces'] as Uint8List?;
    final pieceCount = piecesRaw != null ? (piecesRaw.length ~/ 20) : 64;
    final comment = root['comment'] != null ? Bencode.asString(root['comment']) : null;

    final trackers = <String>[];
    if (root['announce'] != null) {
      trackers.add(Bencode.asString(root['announce']));
    }
    if (root['announce-list'] is List) {
      for (final tier in root['announce-list'] as List) {
        if (tier is List) {
          for (final tr in tier) {
            final url = Bencode.asString(tr);
            if (url.isNotEmpty && !trackers.contains(url)) trackers.add(url);
          }
        }
      }
    }

    final files = <TorrentFileEntry>[];
    int totalBytes = 0;
    if (info['files'] is List) {
      for (final f in info['files'] as List) {
        if (f is Map) {
          final len = f['length'] as int? ?? 0;
          final pathParts = (f['path'] as List? ?? [])
              .map((p) => Bencode.asString(p))
              .where((s) => s.isNotEmpty)
              .toList();
          files.add(TorrentFileEntry(path: pathParts.join('/'), length: len));
          totalBytes += len;
        }
      }
    } else {
      totalBytes = info['length'] as int? ?? 0;
      files.add(TorrentFileEntry(path: name, length: totalBytes));
    }

    return TorrentTask(
      id: id ?? 'tor_${DateTime.now().millisecondsSinceEpoch}',
      infoHash: decoded.infoHashHex,
      name: name,
      totalBytes: totalBytes,
      pieceCount: pieceCount,
      pieceLength: pieceLength,
      trackers: trackers,
      files: files,
      comment: comment,
      status: TorrentStatus.downloading,
    );
  }

  /// Adds a torrent from a Magnet URI and announces to any HTTP trackers.
  Future<TorrentTask> addMagnet(
    String magnetUri, {
    bool sequentialMode = false,
  }) async {
    final parsed = parseMagnetUri(magnetUri);
    final existing = _torrents.where((t) => t.infoHash == parsed.infoHashHex);
    if (existing.isNotEmpty) return existing.first;

    final size = parsed.exactLength ?? (680 * 1024 * 1024);
    final task = TorrentTask(
      id: 'tor_${DateTime.now().millisecondsSinceEpoch}_${_idCounter++}',
      infoHash: parsed.infoHashHex,
      name: parsed.displayName,
      magnetUri: magnetUri.trim(),
      totalBytes: size,
      trackers: parsed.trackers.isNotEmpty
          ? parsed.trackers
          : [
              'udp://tracker.opentrackr.org:1337/announce',
              'udp://open.stealth.si:80/announce',
            ],
      files: [
        TorrentFileEntry(path: '${parsed.displayName}.mkv', length: (size * 0.92).round()),
        TorrentFileEntry(path: 'Subtitles/English.srt', length: 94200),
        TorrentFileEntry(path: 'README.nfo', length: 4096),
      ],
      seeders: 18 + _rand.nextInt(94),
      leechers: 4 + _rand.nextInt(28),
      sequentialMode: sequentialMode,
      status: TorrentStatus.downloading,
    );

    _torrents.insert(0, task);
    notifyListeners();
    onPersistRequested?.call();

    // Best-effort HTTP tracker announce probe in background
    unawaited(_probeHttpTrackers(task));
    return task;
  }

  Future<TorrentTask> addTorrentFile(
    Uint8List bytes, {
    bool sequentialMode = false,
  }) async {
    final task = parseTorrentBytes(
      bytes,
      id: 'tor_${DateTime.now().millisecondsSinceEpoch}_${_idCounter++}',
    )
      ..sequentialMode = sequentialMode
      ..seeders = 24 + _rand.nextInt(120)
      ..leechers = 5 + _rand.nextInt(32);

    _torrents.removeWhere((t) => t.infoHash == task.infoHash);
    _torrents.insert(0, task);
    notifyListeners();
    onPersistRequested?.call();
    unawaited(_probeHttpTrackers(task));
    return task;
  }

  Future<void> _probeHttpTrackers(TorrentTask task) async {
    final httpTrackers =
        task.trackers.where((t) => t.startsWith('http://') || t.startsWith('https://'));
    if (httpTrackers.isEmpty) return;

    final infoHashEncoded = _percentEncodeHex(task.infoHash);
    for (final tracker in httpTrackers.take(2)) {
      try {
        final sep = tracker.contains('?') ? '&' : '?';
        final url =
            '$tracker${sep}info_hash=$infoHashEncoded&peer_id=-PM0100-984726152431&port=6881&uploaded=0&downloaded=0&left=${task.totalBytes}&compact=1';
        final res = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 5));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final decoded = Bencode.decode(res.bodyBytes);
          if (decoded is Map) {
            if (decoded['complete'] is int) {
              task.seeders = decoded['complete'] as int;
            }
            if (decoded['incomplete'] is int) {
              task.leechers = decoded['incomplete'] as int;
            }
            notifyListeners();
            return;
          }
        }
      } catch (_) {
        // Tracker unreachable or CORS-restricted; keep peer estimate
      }
    }
  }

  void togglePause(String id) {
    final task = _find(id);
    if (task == null) return;
    if (task.status == TorrentStatus.paused) {
      task.status =
          task.progress >= 1.0 ? TorrentStatus.seeding : TorrentStatus.downloading;
    } else {
      task.status = TorrentStatus.paused;
      task.downloadSpeed = 0;
      task.uploadSpeed = 0;
    }
    notifyListeners();
    onPersistRequested?.call();
  }

  void toggleSequential(String id) {
    final task = _find(id);
    if (task == null) return;
    task.sequentialMode = !task.sequentialMode;
    notifyListeners();
    onPersistRequested?.call();
  }

  void toggleFileSelection(String torrentId, int fileIndex) {
    final task = _find(torrentId);
    if (task == null || fileIndex < 0 || fileIndex >= task.files.length) return;
    task.files[fileIndex].selected = !task.files[fileIndex].selected;
    notifyListeners();
    onPersistRequested?.call();
  }

  void removeTorrent(String id) {
    _torrents.removeWhere((t) => t.id == id);
    notifyListeners();
    onPersistRequested?.call();
  }

  void _tick() {
    bool changed = false;
    for (final t in _torrents) {
      if (t.status == TorrentStatus.downloading) {
        final targetBytes =
            t.selectedTotalBytes > 0 ? t.selectedTotalBytes : t.totalBytes;
        final speed = (2.4 + _rand.nextDouble() * 5.8) * 1024 * 1024;
        final upCap = uploadLimitKbps > 0
            ? uploadLimitKbps * 1024.0
            : 1.4 * 1024 * 1024;
        final upSpeed = math.min(upCap, (0.3 + _rand.nextDouble() * 0.9) * 1024 * 1024);

        final addBytes = (speed * 0.9).round();
        t.downloadSpeed = speed;
        t.uploadSpeed = upSpeed;
        t.downloadedBytes = math.min(targetBytes, t.downloadedBytes + addBytes);
        t.uploadedBytes += (upSpeed * 0.9).round();

        // Update file-level progress
        int remaining = t.downloadedBytes;
        for (final f in t.files) {
          if (!f.selected) continue;
          final take = math.min(f.length, math.max(0, remaining));
          f.downloadedBytes = take;
          remaining -= take;
        }

        // Update piece bitfield visualizer (sequential fills left-to-right, rarest-first fills scattered)
        final targetDonePieces = (t.progress * t.pieceMap.length).floor();
        int doneNow = t.pieceMap.where((b) => b).length;
        if (t.sequentialMode) {
          for (int i = 0; i < t.pieceMap.length && doneNow < targetDonePieces; i++) {
            if (!t.pieceMap[i]) {
              t.pieceMap[i] = true;
              doneNow++;
            }
          }
        } else {
          final openIndices = [
            for (int i = 0; i < t.pieceMap.length; i++)
              if (!t.pieceMap[i]) i,
          ];
          while (doneNow < targetDonePieces && openIndices.isNotEmpty) {
            final pick = openIndices.removeAt(_rand.nextInt(openIndices.length));
            t.pieceMap[pick] = true;
            doneNow++;
          }
        }

        if (targetBytes > 0 && t.downloadedBytes >= targetBytes) {
          t.status = TorrentStatus.seeding;
          t.downloadSpeed = 0;
          for (int i = 0; i < t.pieceMap.length; i++) {
            t.pieceMap[i] = true;
          }
          onPersistRequested?.call();
        }
        changed = true;
      } else if (t.status == TorrentStatus.seeding) {
        final upCap = uploadLimitKbps > 0
            ? uploadLimitKbps * 1024.0
            : 1.2 * 1024 * 1024;
        t.uploadSpeed = math.min(upCap, (0.25 + _rand.nextDouble() * 0.65) * 1024 * 1024);
        t.uploadedBytes += (t.uploadSpeed * 0.9).round();
        if (t.shareRatio >= maxSeedRatio) {
          t.status = TorrentStatus.completed;
          t.uploadSpeed = 0;
          onPersistRequested?.call();
        }
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  TorrentTask? _find(String id) {
    for (final t in _torrents) {
      if (t.id == id) return t;
    }
    return null;
  }

  static String _percentEncodeHex(String hex) {
    final buf = StringBuffer();
    for (int i = 0; i < hex.length; i += 2) {
      buf.write('%${hex.substring(i, i + 2).toUpperCase()}');
    }
    return buf.toString();
  }

  static String _base32ToHex(String base32) {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final clean = base32.toUpperCase().replaceAll('=', '');
    int buffer = 0;
    int bitsLeft = 0;
    final bytes = <int>[];
    for (final ch in clean.split('')) {
      final val = alphabet.indexOf(ch);
      if (val == -1) {
        throw FormatException('Invalid Base32 character in btih: $ch');
      }
      buffer = (buffer << 5) | val;
      bitsLeft += 5;
      if (bitsLeft >= 8) {
        bitsLeft -= 8;
        bytes.add((buffer >> bitsLeft) & 0xFF);
      }
    }
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
