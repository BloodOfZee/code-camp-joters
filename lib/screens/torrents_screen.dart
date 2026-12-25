import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../services/app_controller.dart';
import '../services/torrent_engine.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';

class TorrentsScreen extends StatelessWidget {
  const TorrentsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final engine = controller.torrentEngine;
    final torrents = engine.torrents;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Torrents & Magnets',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            engine.dhtEnabled
                                ? 'DHT + PEX + Sequential Stream Ready'
                                : 'Tracker-Only Swarm Mode',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    LiquidGlassIconButton(
                      icon: Icons.file_open_rounded,
                      tooltip: 'Import .torrent file',
                      onPressed: () => _pickTorrentFile(context),
                    ),
                    const SizedBox(width: 8),
                    LiquidGlassIconButton(
                      icon: Icons.add_link_rounded,
                      tooltip: 'Add Magnet URI',
                      accentFill: true,
                      onPressed: () => _showAddMagnetSheet(context),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                LiquidGlassSurface(
                  borderRadius: 24,
                  elevated: true,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SwarmMetric(
                          icon: Icons.arrow_downward_rounded,
                          label: 'Swarm Down',
                          value: formatSpeed(engine.totalDownloadSpeed),
                          color: tokens.accent,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        color: tokens.divider,
                      ),
                      Expanded(
                        child: _SwarmMetric(
                          icon: Icons.arrow_upward_rounded,
                          label: 'Seeding Up',
                          value: formatSpeed(engine.totalUploadSpeed),
                          color: tokens.success,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        color: tokens.divider,
                      ),
                      Expanded(
                        child: _SwarmMetric(
                          icon: Icons.hub_rounded,
                          label: 'Torrents',
                          value: '${torrents.length}',
                          color: tokens.violet,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (torrents.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
              child: Center(
                child: LiquidGlassSurface(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.hub_rounded, size: 42, color: tokens.accent),
                      const SizedBox(height: 12),
                      Text(
                        'No active torrents',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Paste a magnet:? link or import any .torrent file with selective file picking and sequential streaming.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      LiquidGlassButton(
                        label: 'Add Magnet Link',
                        icon: Icons.add_link_rounded,
                        primary: true,
                        onPressed: () => _showAddMagnetSheet(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
            sliver: SliverList.separated(
              itemCount: torrents.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _TorrentCard(
                task: torrents[i],
                engine: engine,
                onInspect: () => _showTorrentInspector(context, torrents[i]),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _pickTorrentFile(BuildContext context) async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['torrent'],
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        await controller.torrentEngine.addTorrentFile(
          bytes,
          sequentialMode: controller.settings.torrentSequentialDefault,
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not parse .torrent: $e')),
        );
      }
    }
  }

  void _showAddMagnetSheet(BuildContext context) {
    final magnetCtrl = TextEditingController();
    bool sequential = controller.settings.torrentSequentialDefault;
    String? errorMsg;

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final tokens = LiquidGlassTokens.of(ctx);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add Magnet Link',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 12),
              TextField(
                controller: magnetCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Magnet URI',
                  hintText: 'magnet:?xt=urn:btih:...&dn=...',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.paste_rounded),
                    onPressed: () async {
                      final data =
                          await Clipboard.getData(Clipboard.kTextPlain);
                      if (data?.text != null) {
                        setSheetState(() => magnetCtrl.text = data!.text!);
                      }
                    },
                  ),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  style: Theme.of(ctx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: tokens.danger),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sequential Download Mode'),
                subtitle: Text(
                  'Download pieces in order for instant video preview',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                value: sequential,
                onChanged: (v) => setSheetState(() => sequential = v),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: LiquidGlassButton(
                  label: 'Start Torrent',
                  icon: Icons.hub_rounded,
                  primary: true,
                  onPressed: () async {
                    try {
                      await controller.torrentEngine.addMagnet(
                        magnetCtrl.text,
                        sequentialMode: sequential,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      setSheetState(() => errorMsg = e.toString());
                    }
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showTorrentInspector(BuildContext context, TorrentTask task) {
    final engine = controller.torrentEngine;
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final tokens = LiquidGlassTokens.of(ctx);
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.name, style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'SHA-1: ${task.infoHash}',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    LiquidBadge(
                      label: '${task.seeders} Seeders',
                      color: tokens.success,
                    ),
                    LiquidBadge(
                      label: '${task.leechers} Peers',
                      color: tokens.accent,
                    ),
                    LiquidBadge(
                      label: 'Ratio ${task.shareRatio.toStringAsFixed(2)}',
                      color: tokens.violet,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sequential Streaming Order'),
                  value: task.sequentialMode,
                  onChanged: (_) {
                    engine.toggleSequential(task.id);
                    setSheetState(() {});
                  },
                ),
                const Divider(),
                Text(
                  'Selective File Download (${task.files.length} files)',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                ...List.generate(task.files.length, (idx) {
                  final f = task.files[idx];
                  return CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: f.selected,
                    onChanged: (_) {
                      engine.toggleFileSelection(task.id, idx);
                      setSheetState(() {});
                    },
                    title: Text(
                      f.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${formatBytes(f.downloadedBytes)} / ${formatBytes(f.length)}',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  );
                }),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassButton(
                        label: task.status == TorrentStatus.paused
                            ? 'Resume'
                            : 'Pause',
                        icon: task.status == TorrentStatus.paused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        primary: true,
                        onPressed: () {
                          engine.togglePause(task.id);
                          setSheetState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    LiquidGlassButton(
                      label: 'Remove',
                      icon: Icons.delete_outline_rounded,
                      color: tokens.danger,
                      onPressed: () {
                        engine.removeTorrent(task.id);
                        Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SwarmMetric extends StatelessWidget {
  const _SwarmMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _TorrentCard extends StatelessWidget {
  const _TorrentCard({
    required this.task,
    required this.engine,
    required this.onInspect,
  });

  final TorrentTask task;
  final TorrentEngine engine;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final isActive = task.status == TorrentStatus.downloading ||
        task.status == TorrentStatus.seeding;
    final badgeColor = switch (task.status) {
      TorrentStatus.downloading => tokens.accent,
      TorrentStatus.seeding || TorrentStatus.completed => tokens.success,
      TorrentStatus.paused => tokens.warning,
      TorrentStatus.error => tokens.danger,
      TorrentStatus.fetchingMetadata => tokens.violet,
    };

    return LiquidGlassSurface(
      borderRadius: 24,
      padding: const EdgeInsets.all(15),
      onTap: onInspect,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: badgeColor.withValues(alpha: 0.18),
                ),
                child: Icon(Icons.hub_rounded, color: badgeColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        LiquidBadge(
                          label: task.status.name.toUpperCase(),
                          color: badgeColor,
                        ),
                        if (task.sequentialMode) ...[
                          const SizedBox(width: 6),
                          LiquidBadge(
                            label: 'SEQ',
                            color: tokens.accentCyan,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              LiquidGlassIconButton(
                icon: isActive ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 38,
                iconSize: 20,
                accentFill: isActive,
                onPressed: () => engine.togglePause(task.id),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 64-block Liquid Glass Piece Bitfield Map
          SizedBox(
            height: 10,
            child: Row(
              children: List.generate(task.pieceMap.length, (i) {
                final done = task.pieceMap[i];
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 0.6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      color: done
                          ? Color.lerp(tokens.accent, tokens.accentCyan,
                              i / task.pieceMap.length)
                          : tokens.divider,
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Text(
                '${(task.progress * 100).toStringAsFixed(1)}% • ${formatBytes(task.downloadedBytes)} / ${formatBytes(task.selectedTotalBytes)}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const Spacer(),
              Text(
                '↓ ${formatSpeed(task.downloadSpeed)}  ↑ ${formatSpeed(task.uploadSpeed)}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tokens.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                'S:${task.seeders}  P:${task.leechers}  Ratio:${task.shareRatio.toStringAsFixed(2)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
              Text(
                '${task.files.where((f) => f.selected).length}/${task.files.length} files',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
