# PrismDM — Liquid Glass Download Manager

A cross-platform **Flutter** download manager inspired by **1DM+**, crafted in Apple's adaptive Light & Dark **Liquid Glass** design language (optical refraction blur, Fresnel specular rim highlights, animated light caustics, and floating glass pill navigation).

## Features

- **Multi-Part Accelerated Download Engine** (`lib/services/download_engine.dart`, `lib/services/download_transport_io.dart`)
  - Up to **32 parallel HTTP/HTTPS Range connections** per download with direct `RandomAccessFile` byte-offset writes for zero-copy assembly.
  - Persistent per-segment pause/resume, automatic exponential-backoff retry, and real-time multi-segment chunk visualization.
  - Queue concurrency limits, priority ordering, real-time token-bucket global/per-task bandwidth speed limiter, and live throughput sparkline.
  - Off-peak **Download Scheduler** with configurable start/stop time windows, Wi-Fi-only policy, low-battery pause, and clipboard URL/magnet auto-detection.
- **Media / Link Sniffer & Batch URL Grabber** (`lib/services/media_sniffer.dart`, `lib/services/download_engine.dart`)
  - Intercepts `<video>`, `<audio>`, HLS (`.m3u8`), DASH (`.mpd`), MP4, FLAC, PDFs, APKs, archives, and magnet links via injected browser JS hooks and direct HTML page scanning.
  - Wildcard batch URL expansion (`[01-12]`, `[a-z]`) and multi-line URL extraction with live preview.
- **Built-in Browser with High-Strength Ad Blocker** (`lib/services/adblock_engine.dart`, `lib/screens/browser_screen.dart`)
  - EasyList, EasyPrivacy, OISD Popup/Malvertising, and NoCoin Cryptominer rule engine supporting `||domain^`, `@@||exception^`, hosts-file (`0.0.0.0`), URL patterns, and cosmetic CSS element hiding.
  - Aggressive `window.open` popup/popunder blocking, live filter subscription updates, per-site shield whitelist, custom rules, multi-tab switcher (regular & private/incognito), and foldered bookmarks.
- **BitTorrent & Magnet Link Engine** (`lib/services/bencode.dart`, `lib/services/torrent_engine.dart`)
  - Standards-compliant Bencode encoder/decoder computing real SHA-1 `info_hash` from `.torrent` files.
  - Magnet URI parser supporting both 40-char hex and 32-char Base32 `urn:btih` hashes, selective file download checkboxes, sequential streaming mode, HTTP tracker announce probing, and a 64-block piece bitfield visualizer.
- **Smart File Categories & Storage Browser** (`lib/screens/files_screen.dart`)
  - Automatic routing into `Video`, `Audio`, `Documents`, `Compressed`, `Programs`, `Images`, `Torrents`, and `General` with storage breakdown bar, search, and sort.
- **Account, Settings & Cloud Backup** (`lib/services/backup_service.dart`, `lib/screens/settings_screen.dart`)
  - Portable `.prismbackup` snapshots covering account profile, settings, ad-block rules/whitelists, bookmarks, downloads, and torrents with SHA-256 verification and optional HMAC-SHA256 authenticated passphrase encryption.
  - Supports **Google Drive (`appDataFolder` v3 REST API)**, **WebDAV / Nextcloud**, **S3-compatible endpoints**, and **Local Encrypted Vault** with Merge or Replace restore modes.

## Running & Building

```bash
# Install dependencies
flutter pub get

# Run unit & widget tests (includes real local HTTP Range multi-part download test)
flutter test

# Static analysis
flutter analyze

# Run on Android / iOS device
flutter run

# Build Android APK
flutter build apk --release

# Build Web preview
flutter build web
```
