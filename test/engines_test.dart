import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_dm/models/browser_and_cloud_models.dart';
import 'package:prism_dm/models/download_models.dart';
import 'package:prism_dm/services/adblock_engine.dart';
import 'package:prism_dm/services/backup_service.dart';
import 'package:prism_dm/services/bencode.dart';
import 'package:prism_dm/services/download_engine.dart';
import 'package:prism_dm/services/download_transport.dart';
import 'package:prism_dm/services/download_transport_io.dart';
import 'package:prism_dm/services/media_sniffer.dart';
import 'package:prism_dm/services/torrent_engine.dart';

void main() {
  group('Multi-Part HTTP Range Download Transport (Real Local Server)', () {
    test('downloads a file across 4 parallel HTTP Range chunks identically', () async {
      // Generate deterministic 512 KB binary payload
      final payload = Uint8List.fromList(
        List<int>.generate(512 * 1024, (i) => (i * 31 + 17) & 0xFF),
      );
      final expectedSha = sha256.convert(payload).toString();

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      int rangeRequestCount = 0;
      server.listen((req) async {
        req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'application/octet-stream');

        if (req.method == 'HEAD') {
          req.response.headers.contentLength = payload.length;
          await req.response.close();
          return;
        }

        final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
        if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
          rangeRequestCount++;
          final parts = rangeHeader.substring(6).split('-');
          final start = int.parse(parts[0]);
          final end = parts[1].isEmpty ? payload.length - 1 : int.parse(parts[1]);
          final slice = payload.sublist(start, end + 1);

          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-$end/${payload.length}',
          );
          req.response.headers.contentLength = slice.length;
          req.response.add(slice);
          await req.response.close();
        } else {
          req.response.headers.contentLength = payload.length;
          req.response.add(payload);
          await req.response.close();
        }
      });

      final tempDir = await Directory.systemTemp.createTemp('prism_dm_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final transport = IoDownloadTransport();
      final url = 'http://127.0.0.1:${server.port}/sample.bin';
      final probe = await transport.probe(url);

      expect(probe.contentLength, payload.length);
      expect(probe.supportsRange, isTrue);

      final outFile = File('${tempDir.path}/sample.bin');
      final task = DownloadTask(
        id: 'test_1',
        url: url,
        fileName: 'sample.bin',
        category: FileCategory.other,
        savePath: outFile.path,
        totalBytes: probe.contentLength,
        supportsRange: probe.supportsRange,
        threadCount: 4,
      );

      await transport.executeDownload(
        task: task,
        token: CancellationToken(),
        getEffectiveSpeedLimitKbps: () => 0,
        userAgent: 'PrismDM-Test',
        maxRetries: 2,
        retryDelaySeconds: 1,
        onProgress: () {},
      );

      expect(task.segments.length, 4);
      expect(rangeRequestCount, greaterThanOrEqualTo(4));
      expect(task.downloadedBytes, payload.length);

      final written = await outFile.readAsBytes();
      expect(sha256.convert(written).toString(), expectedSha);
    });
  });

  group('BatchUrlGrabber', () {
    test('expands zero-padded numeric and alpha wildcard ranges', () {
      final nums = BatchUrlGrabber.expandPattern(
        'https://cdn.example.com/ep_[01-04].mp4',
      );
      expect(nums, [
        'https://cdn.example.com/ep_01.mp4',
        'https://cdn.example.com/ep_02.mp4',
        'https://cdn.example.com/ep_03.mp4',
        'https://cdn.example.com/ep_04.mp4',
      ]);

      final alpha = BatchUrlGrabber.expandPattern(
        'https://cdn.example.com/part_[a-c].zip',
      );
      expect(alpha, [
        'https://cdn.example.com/part_a.zip',
        'https://cdn.example.com/part_b.zip',
        'https://cdn.example.com/part_c.zip',
      ]);
    });
  });

  group('High-Strength AdBlockEngine', () {
    test('blocks ads, trackers, popups, miners and honors whitelists/exceptions', () {
      final engine = AdBlockEngine();

      final ad = engine.evaluate(
        'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js',
      );
      expect(ad.blocked, isTrue);
      expect(ad.category, BlockCategory.ad);

      final tracker = engine.evaluate('https://www.google-analytics.com/g/collect');
      expect(tracker.blocked, isTrue);
      expect(tracker.category, BlockCategory.tracker);

      final popup = engine.evaluate('https://cdn.popads.net/pop.js');
      expect(popup.blocked, isTrue);
      expect(popup.category, BlockCategory.popup);

      final clean = engine.evaluate('https://releases.ubuntu.com/24.04/ubuntu.iso');
      expect(clean.blocked, isFalse);

      // EasyList & hosts ingestion + exception override
      engine.ingestFilterText('''
        ||badnetwork.example^
        0.0.0.0 shady.tracker.test
        @@||allowed.badnetwork.example^
      ''');
      expect(engine.evaluate('https://sub.badnetwork.example/ad.js').blocked, isTrue);
      expect(engine.evaluate('https://shady.tracker.test/ping').blocked, isTrue);
      expect(engine.evaluate('https://allowed.badnetwork.example/ok').blocked, isFalse);

      // Per-site whitelist
      engine.toggleSiteWhitelist('trusted.org');
      expect(
        engine.evaluate(
          'https://doubleclick.net/ad',
          pageHost: 'trusted.org',
        ).blocked,
        isFalse,
      );
    });
  });

  group('MediaSniffer', () {
    test('extracts MP4, HLS, PDF, and magnet URIs from HTML', () {
      final sniffer = MediaSniffer();
      final found = sniffer.sniffFromHtml(
        '''
        <video src="/media/demo_1080p.mp4"></video>
        <source src="https://cdn.site.io/live/master.m3u8">
        <a href="https://docs.site.io/whitepaper.pdf">PDF</a>
        <a href="magnet:?xt=urn:btih:dd8255ecdc7ca55fb0bbf81323d87062db1f6d1c&dn=OpenMovie">Magnet</a>
        ''',
        baseUrl: 'https://site.io/watch',
      );
      expect(found.length, 4);
      expect(found.any((r) => r.url == 'https://site.io/media/demo_1080p.mp4'), isTrue);
      expect(found.any((r) => r.qualityLabel == 'HLS'), isTrue);
      expect(found.any((r) => r.category == FileCategory.torrent), isTrue);
    });
  });

  group('BitTorrent Bencode & Magnet Engine', () {
    test('parses hex & Base32 magnet URIs and decodes .torrent with real SHA-1 info_hash', () {
      final hexMag = TorrentEngine.parseMagnetUri(
        'magnet:?xt=urn:btih:DD8255ECDC7CA55FB0BBF81323D87062DB1F6D1C&dn=Big+Buck+Bunny&tr=udp%3A%2F%2Ftracker.opentrackr.org%3A1337',
      );
      expect(hexMag.infoHashHex, 'dd8255ecdc7ca55fb0bbf81323d87062db1f6d1c');
      expect(hexMag.displayName, 'Big Buck Bunny');
      expect(hexMag.trackers.length, 1);

      // Base32 btih test (32 chars -> 40 hex chars)
      final b32Mag = TorrentEngine.parseMagnetUri(
        'magnet:?xt=urn:btih:3WBFK3G4PSRV7MF37AJSHB4QMLNR63I4&dn=Base32Test',
      );
      expect(b32Mag.infoHashHex.length, 40);

      // Synthetic multi-file .torrent round-trip
      final torrentDict = {
        'announce': 'https://tracker.example.org/announce',
        'comment': 'PrismDM Test Torrent',
        'info': {
          'name': 'PrismPack',
          'piece length': 262144,
          'pieces': Uint8List(40), // 2 pieces * 20 bytes
          'files': [
            {
              'length': 102400,
              'path': ['video', 'clip.mp4'],
            },
            {
              'length': 2048,
              'path': ['readme.txt'],
            },
          ],
        },
      };
      final rawBytes = Bencode.encode(torrentDict);
      final parsed = TorrentEngine.parseTorrentBytes(rawBytes);

      expect(parsed.name, 'PrismPack');
      expect(parsed.infoHash.length, 40);
      expect(parsed.pieceCount, 2);
      expect(parsed.files.length, 2);
      expect(parsed.files[0].path, 'video/clip.mp4');
      expect(parsed.totalBytes, 104448);
    });
  });

  group('Encrypted Cloud BackupService', () {
    test('round-trips encrypted .prismbackup snapshot and rejects wrong passphrase', () {
      final payload = BackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime(2026, 12, 25),
        accountProfile: {'email': 'user@example.com'},
        settings: DownloadSettings(defaultThreadCount: 16, schedulerEnabled: true),
        adBlockConfig: {'blockedAds': 42},
        bookmarks: [
          BookmarkItem(id: 'b1', title: 'Archive', url: 'https://archive.org'),
        ],
        downloads: [],
        torrents: [],
      );

      final encoded = BackupService.encodeSnapshot(
        payload,
        passphrase: 'super-secret-prism-key',
      );
      expect(encoded.encrypted, isTrue);
      expect(encoded.checksumSha256.length, 64);

      final restored = BackupService.decodeSnapshot(
        encoded.serialized,
        passphrase: 'super-secret-prism-key',
      );
      expect(restored.settings.defaultThreadCount, 16);
      expect(restored.settings.schedulerEnabled, isTrue);
      expect(restored.bookmarks.single.url, 'https://archive.org');

      expect(
        () => BackupService.decodeSnapshot(
          encoded.serialized,
          passphrase: 'wrong-passphrase',
        ),
        throwsFormatException,
      );
    });
  });
}
