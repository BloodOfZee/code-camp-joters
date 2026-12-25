class BookmarkItem {
  BookmarkItem({
    required this.id,
    required this.title,
    required this.url,
    this.folder = 'General',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String title;
  String url;
  String folder;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'folder': folder,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BookmarkItem.fromJson(Map<String, dynamic> json) {
    return BookmarkItem(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Bookmark',
      url: json['url'] as String? ?? 'https://',
      folder: json['folder'] as String? ?? 'General',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    );
  }
}

class BrowserTabModel {
  BrowserTabModel({
    required this.id,
    this.title = 'Prism Start',
    this.url = 'https://duckduckgo.com',
    this.isIncognito = false,
    this.isDesktopMode = false,
    this.isLoading = false,
    this.loadProgress = 0,
    this.blockedOnTab = 0,
  });

  final String id;
  String title;
  String url;
  bool isIncognito;
  bool isDesktopMode;
  bool isLoading;
  double loadProgress;
  int blockedOnTab;
}

enum CloudProvider {
  googleDrive,
  webDav,
  nextcloud,
  s3Compatible,
  localVault,
}

extension CloudProviderExt on CloudProvider {
  String get label {
    switch (this) {
      case CloudProvider.googleDrive:
        return 'Google Drive';
      case CloudProvider.webDav:
        return 'WebDAV Cloud';
      case CloudProvider.nextcloud:
        return 'Nextcloud';
      case CloudProvider.s3Compatible:
        return 'S3 / R2 Storage';
      case CloudProvider.localVault:
        return 'Local Encrypted Vault';
    }
  }

  String get subtitle {
    switch (this) {
      case CloudProvider.googleDrive:
        return 'AppData hidden folder sync via Google Drive v3 API';
      case CloudProvider.webDav:
        return 'Sync with Koofr, pCloud, OwnCloud, or any WebDAV host';
      case CloudProvider.nextcloud:
        return 'Self-hosted Nextcloud remote.php/dav backup sync';
      case CloudProvider.s3Compatible:
        return 'Presigned / S3-compatible bucket snapshot upload';
      case CloudProvider.localVault:
        return 'Portable encrypted .prismbackup snapshot on device';
    }
  }
}

class CloudAccount {
  CloudAccount({
    this.provider = CloudProvider.googleDrive,
    this.displayName = 'Not signed in',
    this.email = '',
    this.serverUrl = '',
    this.username = '',
    this.secretOrToken = '',
    this.isConnected = false,
    this.lastSyncedAt,
  });

  CloudProvider provider;
  String displayName;
  String email;
  String serverUrl;
  String username;
  String secretOrToken;
  bool isConnected;
  DateTime? lastSyncedAt;

  Map<String, dynamic> toJson({bool includeSecrets = false}) => {
        'provider': provider.name,
        'displayName': displayName,
        'email': email,
        'serverUrl': serverUrl,
        'username': username,
        if (includeSecrets) 'secretOrToken': secretOrToken,
        'isConnected': isConnected,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
      };

  factory CloudAccount.fromJson(Map<String, dynamic> json) {
    return CloudAccount(
      provider: CloudProvider.values.firstWhere(
        (p) => p.name == json['provider'],
        orElse: () => CloudProvider.googleDrive,
      ),
      displayName: json['displayName'] as String? ?? 'Not signed in',
      email: json['email'] as String? ?? '',
      serverUrl: json['serverUrl'] as String? ?? '',
      username: json['username'] as String? ?? '',
      secretOrToken: json['secretOrToken'] as String? ?? '',
      isConnected: json['isConnected'] as bool? ?? false,
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.tryParse(json['lastSyncedAt'] as String)
          : null,
    );
  }
}

class BackupSnapshotMeta {
  BackupSnapshotMeta({
    required this.id,
    required this.createdAt,
    required this.provider,
    required this.encrypted,
    required this.sizeBytes,
    required this.bookmarkCount,
    required this.downloadCount,
    required this.torrentCount,
    required this.checksumSha256,
    this.payloadJson,
  });

  final String id;
  final DateTime createdAt;
  final CloudProvider provider;
  final bool encrypted;
  final int sizeBytes;
  final int bookmarkCount;
  final int downloadCount;
  final int torrentCount;
  final String checksumSha256;
  final String? payloadJson;

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'provider': provider.name,
        'encrypted': encrypted,
        'sizeBytes': sizeBytes,
        'bookmarkCount': bookmarkCount,
        'downloadCount': downloadCount,
        'torrentCount': torrentCount,
        'checksumSha256': checksumSha256,
        'payloadJson': payloadJson,
      };

  factory BackupSnapshotMeta.fromJson(Map<String, dynamic> json) {
    return BackupSnapshotMeta(
      id: json['id'] as String,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      provider: CloudProvider.values.firstWhere(
        (p) => p.name == json['provider'],
        orElse: () => CloudProvider.localVault,
      ),
      encrypted: json['encrypted'] as bool? ?? false,
      sizeBytes: json['sizeBytes'] as int? ?? 0,
      bookmarkCount: json['bookmarkCount'] as int? ?? 0,
      downloadCount: json['downloadCount'] as int? ?? 0,
      torrentCount: json['torrentCount'] as int? ?? 0,
      checksumSha256: json['checksumSha256'] as String? ?? '',
      payloadJson: json['payloadJson'] as String?,
    );
  }
}
