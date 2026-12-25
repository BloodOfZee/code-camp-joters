import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/browser_and_cloud_models.dart';
import '../models/download_models.dart';
import '../services/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _passphraseCtrl = TextEditingController();
  bool _backingUp = false;

  @override
  void dispose() {
    _passphraseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final s = widget.controller.settings;
    final account = widget.controller.cloudAccount;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 12,
        16,
        120,
      ),
      children: [
        Text('Settings & Cloud Sync',
            style: Theme.of(context).textTheme.headlineSmall),
        Text(
          'Engine tuning, scheduler, ad shield & encrypted cloud backup',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),

        // 1. Account & Cloud Backup Card
        LiquidGlassSurface(
          borderRadius: 26,
          elevated: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [tokens.accent, tokens.violet],
                      ),
                    ),
                    child: const Icon(
                      Icons.cloud_done_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.isConnected
                              ? account.displayName
                              : 'Account & Cloud Backup',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          account.isConnected
                              ? '${account.provider.label} • ${account.email.isNotEmpty ? account.email : account.serverUrl}'
                              : 'Sync settings, bookmarks & filters to Google Drive or WebDAV',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  LiquidGlassButton(
                    label: account.isConnected ? 'Edit' : 'Connect',
                    compact: true,
                    primary: !account.isConnected,
                    onPressed: () => _showConnectCloudSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: CloudProvider.values.map((p) {
                  final selected = account.provider == p;
                  return ChoiceChip(
                    label: Text(p.label, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) {
                      account.provider = p;
                      widget.controller.updateCloudAccount(account);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Zero-Knowledge Encrypted Backups'),
                subtitle: Text(
                  'HMAC-SHA256 authenticated encryption before cloud upload',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: s.encryptBackups,
                onChanged: (v) =>
                    widget.controller.updateSettings((cfg) => cfg.encryptBackups = v),
              ),
              if (s.encryptBackups) ...[
                TextField(
                  controller: _passphraseCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Backup Encryption Passphrase (optional)',
                    hintText: 'Leave blank for unencrypted JSON snapshot',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: LiquidGlassButton(
                      label: _backingUp ? 'Backing up...' : 'Backup Now',
                      icon: Icons.cloud_upload_rounded,
                      primary: true,
                      onPressed: _backingUp ? null : () => _runBackup(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: 'Restore / Import',
                      icon: Icons.cloud_download_rounded,
                      onPressed: () => _showRestoreSheet(context),
                    ),
                  ),
                ],
              ),
              if (widget.controller.backupHistory.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Recent Snapshots (${widget.controller.backupHistory.length})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                ...widget.controller.backupHistory.take(3).map((snap) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: LiquidGlassSurface(
                      borderRadius: 16,
                      subtle: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            snap.encrypted
                                ? Icons.lock_rounded
                                : Icons.description_rounded,
                            size: 18,
                            color: snap.encrypted
                                ? tokens.success
                                : tokens.accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${snap.provider.label} • ${formatBytes(snap.sizeBytes)}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${snap.bookmarkCount} bookmarks, ${snap.downloadCount} downloads • SHA ${snap.checksumSha256.substring(0, 8)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy snapshot JSON',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            onPressed: snap.payloadJson == null
                                ? null
                                : () {
                                    Clipboard.setData(
                                      ClipboardData(text: snap.payloadJson!),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Copied .prismbackup snapshot to clipboard'),
                                      ),
                                    );
                                  },
                          ),
                          IconButton(
                            tooltip: 'Restore snapshot',
                            icon: Icon(
                              Icons.restore_rounded,
                              size: 20,
                              color: tokens.accent,
                            ),
                            onPressed: snap.payloadJson == null
                                ? null
                                : () => _restoreSnapshot(
                                      context,
                                      snap.payloadJson!,
                                    ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Adaptive Liquid Glass Appearance
        LiquidGlassSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Liquid Glass Appearance',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              LiquidSegmentedControl<AppThemePreference>(
                values: AppThemePreference.values,
                selected: s.themePreference,
                labelBuilder: (p) => switch (p) {
                  AppThemePreference.system => 'Adaptive System',
                  AppThemePreference.light => 'Light Glass',
                  AppThemePreference.dark => 'Dark Glass',
                },
                onChanged: widget.controller.setThemePreference,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Multi-Part Download Engine Settings
        LiquidGlassSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Multi-Part Download Engine',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Default Parallel Parts: ${s.defaultThreadCount}'),
                  const Spacer(),
                  LiquidBadge(label: '1–32', color: tokens.accent),
                ],
              ),
              Slider(
                value: s.defaultThreadCount.toDouble(),
                min: 1,
                max: 32,
                divisions: 31,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.defaultThreadCount = v.round()),
              ),
              Row(
                children: [
                  Text('Max Concurrent Downloads: ${s.maxConcurrentDownloads}'),
                  const Spacer(),
                  LiquidBadge(label: 'QUEUE', color: tokens.accentCyan),
                ],
              ),
              Slider(
                value: s.maxConcurrentDownloads.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                onChanged: (v) => widget.controller.updateSettings(
                  (cfg) => cfg.maxConcurrentDownloads = v.round(),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Clipboard URL & Magnet Auto-Detect'),
                value: s.clipboardAutoDetect,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.clipboardAutoDetect = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Download on Wi-Fi Only'),
                value: s.wifiOnly,
                onChanged: (v) =>
                    widget.controller.updateSettings((cfg) => cfg.wifiOnly = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pause on Low Battery (< 15%)'),
                value: s.pauseOnLowBattery,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.pauseOnLowBattery = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Download Scheduler Card
        LiquidGlassSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Download Scheduler',
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  LiquidBadge(
                    label: s.schedulerEnabled
                        ? (s.isWithinScheduleWindow(DateTime.now())
                            ? 'WINDOW OPEN'
                            : 'WAITING')
                        : 'OFF',
                    color: s.schedulerEnabled
                        ? tokens.violet
                        : tokens.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable Off-Peak Schedule Window'),
                subtitle: Text(
                  'Automatically starts queued downloads between ${_fmt(s.scheduleStartHour, s.scheduleStartMinute)} and ${_fmt(s.scheduleEndHour, s.scheduleEndMinute)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: s.schedulerEnabled,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.schedulerEnabled = v),
              ),
              if (s.schedulerEnabled)
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassButton(
                        label:
                            'Start: ${_fmt(s.scheduleStartHour, s.scheduleStartMinute)}',
                        icon: Icons.access_time_rounded,
                        compact: true,
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: s.scheduleStartHour,
                              minute: s.scheduleStartMinute,
                            ),
                          );
                          if (picked != null) {
                            widget.controller.updateSettings((cfg) {
                              cfg.scheduleStartHour = picked.hour;
                              cfg.scheduleStartMinute = picked.minute;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LiquidGlassButton(
                        label:
                            'Stop: ${_fmt(s.scheduleEndHour, s.scheduleEndMinute)}',
                        icon: Icons.timer_off_rounded,
                        compact: true,
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: s.scheduleEndHour,
                              minute: s.scheduleEndMinute,
                            ),
                          );
                          if (picked != null) {
                            widget.controller.updateSettings((cfg) {
                              cfg.scheduleEndHour = picked.hour;
                              cfg.scheduleEndMinute = picked.minute;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 5. Torrent & Privacy Settings
        LiquidGlassSurface(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('BitTorrent & Privacy',
                  style: Theme.of(context).textTheme.titleMedium),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable DHT & Peer Exchange (PEX)'),
                value: s.torrentDhtEnabled,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.torrentDhtEnabled = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sequential Streaming by Default'),
                value: s.torrentSequentialDefault,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.torrentSequentialDefault = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('DNS-over-HTTPS (Encrypted DNS)'),
                value: s.dohEnabled,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.dohEnabled = v),
              ),
              Text(
                'Max Seed Ratio: ${s.torrentMaxSeedRatio.toStringAsFixed(1)}x',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Slider(
                value: s.torrentMaxSeedRatio.clamp(0.5, 5.0),
                min: 0.5,
                max: 5.0,
                divisions: 9,
                onChanged: (v) => widget.controller
                    .updateSettings((cfg) => cfg.torrentMaxSeedRatio = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _runBackup(BuildContext context) async {
    setState(() => _backingUp = true);
    try {
      final res = await widget.controller.createCloudBackup(
        passphrase: _passphraseCtrl.text.trim().isEmpty
            ? null
            : _passphraseCtrl.text.trim(),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.statusMessage)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  void _restoreSnapshot(BuildContext context, String serialized) {
    try {
      widget.controller.restoreFromSerializedBackup(
        serialized,
        passphrase: _passphraseCtrl.text.trim().isEmpty
            ? null
            : _passphraseCtrl.text.trim(),
        mergeMode: true,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Restored settings, bookmarks, and filter rules!'),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Restore failed: $e')),
      );
    }
  }

  void _showConnectCloudSheet(BuildContext context) {
    final acc = widget.controller.cloudAccount;
    final nameCtrl = TextEditingController(
      text: acc.isConnected ? acc.displayName : 'My Prism Account',
    );
    final emailCtrl = TextEditingController(text: acc.email);
    final urlCtrl = TextEditingController(text: acc.serverUrl);
    final userCtrl = TextEditingController(text: acc.username);
    final secretCtrl = TextEditingController(text: acc.secretOrToken);

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Connect ${acc.provider.label}',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              acc.provider.subtitle,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Account Display Name'),
            ),
            const SizedBox(height: 10),
            if (acc.provider == CloudProvider.googleDrive) ...[
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Google Account Email',
                  hintText: 'you@gmail.com',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: secretCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Google Drive OAuth Access Token (optional)',
                  hintText: 'Uses Drive v3 appDataFolder when provided',
                ),
              ),
            ] else if (acc.provider == CloudProvider.webDav ||
                acc.provider == CloudProvider.nextcloud ||
                acc.provider == CloudProvider.s3Compatible) ...[
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Cloud Endpoint URL',
                  hintText:
                      'https://cloud.example.com/remote.php/dav/files/user/PrismDM/',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: userCtrl,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: secretCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'App Password / Token'),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: LiquidGlassButton(
                label: 'Save Cloud Connection',
                icon: Icons.cloud_done_rounded,
                primary: true,
                onPressed: () {
                  widget.controller.updateCloudAccount(
                    CloudAccount(
                      provider: acc.provider,
                      displayName: nameCtrl.text.trim(),
                      email: emailCtrl.text.trim(),
                      serverUrl: urlCtrl.text.trim(),
                      username: userCtrl.text.trim(),
                      secretOrToken: secretCtrl.text.trim(),
                      isConnected: true,
                      lastSyncedAt: acc.lastSyncedAt,
                    ),
                  );
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRestoreSheet(BuildContext context) {
    final jsonCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: _passphraseCtrl.text);
    bool mergeMode = true;

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Restore .prismbackup Snapshot',
                  style: Theme.of(ctx).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: jsonCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Paste .prismbackup JSON',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.paste_rounded),
                      onPressed: () async {
                        final data =
                            await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          setSheetState(() => jsonCtrl.text = data!.text!);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Decryption Passphrase (if encrypted)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Merge with existing bookmarks & downloads'),
                  value: mergeMode,
                  onChanged: (v) => setSheetState(() => mergeMode = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: LiquidGlassButton(
                    label: 'Restore Now',
                    icon: Icons.restore_rounded,
                    primary: true,
                    onPressed: () {
                      try {
                        widget.controller.restoreFromSerializedBackup(
                          jsonCtrl.text.trim(),
                          passphrase: passCtrl.text.trim().isEmpty
                              ? null
                              : passCtrl.text.trim(),
                          mergeMode: mergeMode,
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Backup restored successfully!'),
                          ),
                        );
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Restore error: $e')),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _fmt(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}
