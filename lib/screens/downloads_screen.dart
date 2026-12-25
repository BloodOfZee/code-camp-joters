import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/download_models.dart';
import '../services/app_controller.dart';
import '../services/download_engine.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';

enum _DownloadFilter { all, active, queued, paused, completed }

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({
    super.key,
    required this.controller,
    required this.onOpenAddSheet,
  });

  final AppController controller;
  final VoidCallback onOpenAddSheet;

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  _DownloadFilter _filter = _DownloadFilter.all;
  String _searchQuery = '';
  bool _showSearch = false;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final engine = widget.controller.downloadEngine;
    final tasks = _filteredTasks(engine.tasks);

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
                _buildTopBar(context, tokens),
                if (widget.controller.clipboardCandidateUrl != null) ...[
                  const SizedBox(height: 12),
                  _buildClipboardBanner(context, tokens),
                ],
                const SizedBox(height: 14),
                _buildThroughputHero(context, tokens, engine),
                const SizedBox(height: 14),
                if (_showSearch) ...[
                  LiquidGlassSurface(
                    borderRadius: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      autofocus: true,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Filter downloads by name or URL...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        icon: Icon(Icons.search_rounded, color: tokens.textSecondary),
                        suffixIcon: IconButton(
                          icon: Icon(Icons.close_rounded, color: tokens.textSecondary),
                          onPressed: () => setState(() {
                            _searchQuery = '';
                            _showSearch = false;
                          }),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: LiquidSegmentedControl<_DownloadFilter>(
                        values: _DownloadFilter.values,
                        selected: _filter,
                        labelBuilder: (f) {
                          switch (f) {
                            case _DownloadFilter.all:
                              return 'All (${engine.tasks.length})';
                            case _DownloadFilter.active:
                              return 'Active (${engine.activeTasks.length})';
                            case _DownloadFilter.queued:
                              return 'Queue (${engine.queuedTasks.length})';
                            case _DownloadFilter.paused:
                              final pausedCount = engine.tasks
                                  .where(
                                    (t) =>
                                        t.status == DownloadStatus.paused ||
                                        t.status == DownloadStatus.failed,
                                  )
                                  .length;
                              return 'Paused ($pausedCount)';
                            case _DownloadFilter.completed:
                              return 'Done (${engine.completedTasks.length})';
                          }
                        },
                        onChanged: (f) => setState(() => _filter = f),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (tasks.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
              child: Center(
                child: LiquidGlassSurface(
                  borderRadius: 28,
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              tokens.accent.withValues(alpha: 0.25),
                              tokens.accentCyan.withValues(alpha: 0.16),
                            ],
                          ),
                        ),
                        child: Icon(
                          Icons.downloading_rounded,
                          size: 32,
                          color: tokens.accent,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No downloads in this view',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tap + to start a 32-thread download, batch wildcard list, or page media grab.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 18),
                      LiquidGlassButton(
                        label: 'Add Download',
                        icon: Icons.add_rounded,
                        primary: true,
                        onPressed: widget.onOpenAddSheet,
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
              itemCount: tasks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _DownloadTaskCard(
                task: tasks[index],
                controller: widget.controller,
                onInspect: () => _showTaskInspector(context, tasks[index]),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context, LiquidGlassTokens tokens) {
    final pref = widget.controller.settings.themePreference;
    final themeIcon = switch (pref) {
      AppThemePreference.system => Icons.brightness_auto_rounded,
      AppThemePreference.light => Icons.light_mode_rounded,
      AppThemePreference.dark => Icons.dark_mode_rounded,
    };

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [tokens.accent, tokens.accentCyan, tokens.violet],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.5),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: tokens.accent.withValues(alpha: 0.32),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(
            Icons.bolt_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PrismDM',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                '${widget.controller.settings.defaultThreadCount}-Thread Liquid Engine',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        LiquidGlassIconButton(
          icon: Icons.search_rounded,
          tooltip: 'Search downloads',
          onPressed: () => setState(() => _showSearch = !_showSearch),
        ),
        const SizedBox(width: 8),
        LiquidGlassIconButton(
          icon: Icons.speed_rounded,
          tooltip: 'Speed Limiter',
          color: widget.controller.settings.globalSpeedLimitKbps > 0
              ? tokens.warning
              : null,
          onPressed: () => _showQuickSpeedLimiter(context),
        ),
        const SizedBox(width: 8),
        LiquidGlassIconButton(
          icon: themeIcon,
          tooltip: 'Theme: ${pref.name}',
          onPressed: widget.controller.cycleTheme,
        ),
      ],
    );
  }

  Widget _buildClipboardBanner(BuildContext context, LiquidGlassTokens tokens) {
    final url = widget.controller.clipboardCandidateUrl!;
    final isMagnet = url.startsWith('magnet:');
    return LiquidGlassSurface(
      borderRadius: 20,
      elevated: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Icon(
            isMagnet ? Icons.hub_rounded : Icons.content_paste_go_rounded,
            color: tokens.accent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMagnet
                      ? 'Magnet Link Detected in Clipboard'
                      : 'Download Link Detected in Clipboard',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          LiquidGlassButton(
            label: 'Grab',
            primary: true,
            compact: true,
            onPressed: () async {
              widget.controller.dismissClipboardCandidate();
              if (isMagnet) {
                await widget.controller.torrentEngine.addMagnet(url);
              } else {
                await widget.controller.downloadEngine.enqueue(url: url);
              }
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, size: 18, color: tokens.textSecondary),
            onPressed: widget.controller.dismissClipboardCandidate,
          ),
        ],
      ),
    );
  }

  Widget _buildThroughputHero(
    BuildContext context,
    LiquidGlassTokens tokens,
    DownloadEngine engine,
  ) {
    final speed = engine.totalSpeedBytesPerSec;
    final activeThreads = engine.activeTasks.fold<int>(
      0,
      (sum, t) => sum + math.max(1, t.activeThreadCount),
    );
    final limitKbps = engine.settings.globalSpeedLimitKbps;
    final sched = engine.settings.schedulerEnabled;

    return LiquidGlassSurface(
      borderRadius: 26,
      elevated: true,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: engine.activeTasks.isNotEmpty
                                ? tokens.success
                                : tokens.textTertiary,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          engine.activeTasks.isNotEmpty
                              ? 'ACCELERATING • $activeThreads THREADS'
                              : 'ENGINE READY',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: engine.activeTasks.isNotEmpty
                                    ? tokens.success
                                    : tokens.textSecondary,
                                letterSpacing: 0.7,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatSpeed(speed),
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  LiquidGlassIconButton(
                    icon: Icons.play_arrow_rounded,
                    tooltip: 'Resume all',
                    size: 38,
                    iconSize: 20,
                    color: tokens.success,
                    onPressed: engine.resumeAll,
                  ),
                  const SizedBox(width: 8),
                  LiquidGlassIconButton(
                    icon: Icons.pause_rounded,
                    tooltip: 'Pause all',
                    size: 38,
                    iconSize: 20,
                    color: tokens.warning,
                    onPressed: engine.pauseAll,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            width: double.infinity,
            child: CustomPaint(
              painter: _SpeedSparklinePainter(
                samples: engine.speedHistory,
                lineColor: tokens.accent,
                glowColor: tokens.accentCyan,
                gridColor: tokens.divider,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              LiquidBadge(
                label: '${engine.activeTasks.length} Active',
                color: tokens.accent,
                icon: Icons.bolt_rounded,
              ),
              LiquidBadge(
                label: limitKbps > 0
                    ? 'Cap ${formatBytes(limitKbps * 1024)}/s'
                    : 'Unlimited Speed',
                color: limitKbps > 0 ? tokens.warning : tokens.success,
                icon: Icons.speed_rounded,
              ),
              LiquidBadge(
                label: sched
                    ? 'Sched ${_fmtTime(engine.settings.scheduleStartHour, engine.settings.scheduleStartMinute)}–${_fmtTime(engine.settings.scheduleEndHour, engine.settings.scheduleEndMinute)}'
                    : 'Scheduler Off',
                color: sched ? tokens.violet : tokens.textSecondary,
                icon: Icons.schedule_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<DownloadTask> _filteredTasks(List<DownloadTask> all) {
    return all.where((t) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!t.fileName.toLowerCase().contains(q) &&
            !t.url.toLowerCase().contains(q)) {
          return false;
        }
      }
      switch (_filter) {
        case _DownloadFilter.all:
          return true;
        case _DownloadFilter.active:
          return t.status == DownloadStatus.downloading ||
              t.status == DownloadStatus.probing;
        case _DownloadFilter.queued:
          return t.status == DownloadStatus.queued ||
              t.status == DownloadStatus.scheduled;
        case _DownloadFilter.paused:
          return t.status == DownloadStatus.paused ||
              t.status == DownloadStatus.failed;
        case _DownloadFilter.completed:
          return t.status == DownloadStatus.completed;
      }
    }).toList();
  }

  void _showQuickSpeedLimiter(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    int limitKbps = widget.controller.settings.globalSpeedLimitKbps;
    final presets = [0, 512, 2048, 5120, 10240, 25600];

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Global Bandwidth Limiter',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                limitKbps == 0
                    ? 'Unlimited — using maximum multi-part throughput'
                    : 'Throttled to ${formatBytes(limitKbps * 1024)}/s across active downloads',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: presets.map((p) {
                  final selected = limitKbps == p;
                  return LiquidGlassButton(
                    label: p == 0 ? 'Unlimited' : '${formatBytes(p * 1024)}/s',
                    compact: true,
                    primary: selected,
                    onPressed: () {
                      setSheetState(() => limitKbps = p);
                      widget.controller.updateSettings(
                        (s) => s.globalSpeedLimitKbps = p,
                      );
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Slider(
                value: limitKbps.toDouble().clamp(0, 51200),
                min: 0,
                max: 51200,
                divisions: 100,
                label: limitKbps == 0
                    ? 'Unlimited'
                    : '${formatBytes(limitKbps * 1024)}/s',
                onChanged: (v) {
                  setSheetState(() => limitKbps = v.round());
                  widget.controller.updateSettings(
                    (s) => s.globalSpeedLimitKbps = limitKbps,
                  );
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 16, color: tokens.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Applied live via token-bucket throttling to all parallel chunks.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _showTaskInspector(BuildContext context, DownloadTask task) {
    final tokens = LiquidGlassTokens.of(context);
    final renameCtrl = TextEditingController(text: task.fileName);

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  task.category.icon,
                  color: task.category.accentColor(tokens.isDark),
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    task.fileName,
                    style: Theme.of(ctx).textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task.url,
              style: Theme.of(ctx).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 14),
            LiquidSegmentProgressBar(
              segmentFractions: task.segmentFractions,
              overallProgress: task.progress,
              height: 10,
              color: task.category.accentColor(tokens.isDark),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                LiquidBadge(
                  label:
                      '${formatBytes(task.downloadedBytes)} / ${task.totalBytes > 0 ? formatBytes(task.totalBytes) : "Unknown"}',
                  color: tokens.accent,
                ),
                LiquidBadge(
                  label: '${task.segments.isEmpty ? task.threadCount : task.segments.length} Segments',
                  color: tokens.accentCyan,
                ),
                LiquidBadge(
                  label: task.supportsRange ? 'Range Resumable' : 'Single Stream',
                  color: task.supportsRange ? tokens.success : tokens.warning,
                ),
              ],
            ),
            if (task.segments.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Parallel Segment Map',
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ...task.segments.take(8).map((seg) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(
                          'T${seg.index + 1}',
                          style: Theme.of(ctx).textTheme.labelSmall,
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: seg.progress,
                            minHeight: 6,
                            backgroundColor: tokens.divider,
                            color: seg.isComplete
                                ? tokens.success
                                : tokens.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${(seg.progress * 100).round()}%',
                          textAlign: TextAlign.end,
                          style: Theme.of(ctx).textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: renameCtrl,
              decoration: InputDecoration(
                labelText: 'File Name',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.check_rounded),
                  onPressed: () {
                    widget.controller.downloadEngine
                        .renameTask(task.id, renameCtrl.text);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                LiquidGlassButton(
                  label: 'Boost Priority',
                  icon: Icons.arrow_upward_rounded,
                  compact: true,
                  onPressed: () {
                    widget.controller.downloadEngine.setTaskPriority(task.id, 1);
                    Navigator.pop(ctx);
                  },
                ),
                LiquidGlassButton(
                  label: 'Copy URL',
                  icon: Icons.copy_rounded,
                  compact: true,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: task.url));
                    Navigator.pop(ctx);
                  },
                ),
                LiquidGlassButton(
                  label: 'Delete',
                  icon: Icons.delete_outline_rounded,
                  color: tokens.danger,
                  compact: true,
                  onPressed: () {
                    widget.controller.downloadEngine
                        .removeTask(task.id, deleteFile: true);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _fmtTime(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

class _DownloadTaskCard extends StatelessWidget {
  const _DownloadTaskCard({
    required this.task,
    required this.controller,
    required this.onInspect,
  });

  final DownloadTask task;
  final AppController controller;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final catColor = task.category.accentColor(tokens.isDark);
    final isDownloading = task.status == DownloadStatus.downloading ||
        task.status == DownloadStatus.probing;
    final isCompleted = task.status == DownloadStatus.completed;

    final statusColor = switch (task.status) {
      DownloadStatus.downloading || DownloadStatus.probing => tokens.accent,
      DownloadStatus.completed => tokens.success,
      DownloadStatus.paused => tokens.warning,
      DownloadStatus.failed => tokens.danger,
      DownloadStatus.scheduled => tokens.violet,
      DownloadStatus.queued => tokens.textSecondary,
    };

    final statusLabel = switch (task.status) {
      DownloadStatus.downloading =>
        '${math.max(1, task.activeThreadCount)} THREADS',
      DownloadStatus.probing => 'PROBING',
      DownloadStatus.completed => 'COMPLETED',
      DownloadStatus.paused => 'PAUSED',
      DownloadStatus.failed => 'FAILED',
      DownloadStatus.scheduled => 'SCHEDULED',
      DownloadStatus.queued => 'QUEUED',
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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: catColor.withValues(alpha: tokens.isDark ? 0.22 : 0.14),
                  border: Border.all(
                    color: catColor.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Icon(task.category.icon, color: catColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        LiquidBadge(label: statusLabel, color: statusColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            task.totalBytes > 0
                                ? '${formatBytes(task.downloadedBytes)} / ${formatBytes(task.totalBytes)}'
                                : formatBytes(task.downloadedBytes),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!isCompleted)
                LiquidGlassIconButton(
                  icon: isDownloading
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 40,
                  iconSize: 21,
                  accentFill: isDownloading,
                  color: isDownloading ? Colors.white : tokens.accent,
                  onPressed: () {
                    if (isDownloading) {
                      controller.downloadEngine.pauseTask(task.id);
                    } else {
                      controller.downloadEngine.resumeTask(task.id);
                    }
                  },
                )
              else
                Icon(
                  Icons.check_circle_rounded,
                  color: tokens.success,
                  size: 26,
                ),
            ],
          ),
          const SizedBox(height: 12),
          LiquidSegmentProgressBar(
            segmentFractions: task.segmentFractions,
            overallProgress: task.progress,
            height: 7,
            color: isCompleted ? tokens.success : catColor,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '${(task.progress * 100).toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: tokens.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const Spacer(),
              if (isDownloading) ...[
                Text(
                  formatSpeed(task.speedBytesPerSec),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: tokens.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const SizedBox(width: 10),
                Text(
                  'ETA ${formatEta(task.eta)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ] else if (task.errorMessage != null) ...[
                Flexible(
                  child: Text(
                    task.errorMessage!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: tokens.danger),
                  ),
                ),
              ] else ...[
                Text(
                  task.category.label,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SpeedSparklinePainter extends CustomPainter {
  _SpeedSparklinePainter({
    required this.samples,
    required this.lineColor,
    required this.glowColor,
    required this.gridColor,
  });

  final List<double> samples;
  final Color lineColor;
  final Color glowColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      basePaint,
    );

    if (samples.length < 2) return;
    final maxVal = samples.reduce(math.max);
    final peak = maxVal > 1024 ? maxVal : 1024.0;

    final path = Path();
    final fillPath = Path()..moveTo(0, size.height);

    for (int i = 0; i < samples.length; i++) {
      final x = (i / (samples.length - 1)) * size.width;
      final normalized = (samples[i] / peak).clamp(0.0, 1.0);
      final y = size.height - 3 - normalized * (size.height - 6);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath
      ..lineTo(size.width, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.34),
          glowColor.withValues(alpha: 0.02),
        ],
      ).createShader(Offset.zero & size);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [lineColor, glowColor],
      ).createShader(Offset.zero & size);

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SpeedSparklinePainter oldDelegate) => true;
}

/// Modal Liquid Glass sheet for Single URL, Batch Wildcard Grabber, and Page Link Sniffer.
void showAddDownloadSheet(BuildContext context, AppController controller) {
  final urlCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final batchCtrl = TextEditingController(
    text: 'https://cdn.example.com/archive/episode_[01-05].mp4',
  );
  final grabberUrlCtrl = TextEditingController(text: 'https://archive.org');
  int mode = 0; // 0 = Single, 1 = Batch Wildcard, 2 = Page Sniffer
  int threads = controller.settings.defaultThreadCount;
  bool scheduleLater = false;
  bool grabbing = false;
  String? grabError;

  showLiquidGlassSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final tokens = LiquidGlassTokens.of(ctx);
        final expandedUrls =
            mode == 1 ? BatchUrlGrabber.parseBatchInput(batchCtrl.text) : <String>[];

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'New Accelerated Download',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              LiquidSegmentedControl<int>(
                values: const [0, 1, 2],
                selected: mode,
                labelBuilder: (v) => switch (v) {
                  0 => 'Direct URL',
                  1 => 'Batch / Wildcard',
                  _ => 'Page Sniffer',
                },
                onChanged: (v) => setSheetState(() => mode = v),
              ),
              const SizedBox(height: 16),
              if (mode == 0) ...[
                TextField(
                  controller: urlCtrl,
                  decoration: InputDecoration(
                    labelText: 'Download URL or Magnet Link',
                    hintText: 'https://example.com/file.mp4 or magnet:?xt=...',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.paste_rounded),
                      onPressed: () async {
                        final data =
                            await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          setSheetState(() => urlCtrl.text = data!.text!);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Custom File Name (optional)',
                    hintText: 'Auto-detected from URL or server headers',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      'Parallel Parts: $threads threads',
                      style: Theme.of(ctx).textTheme.titleSmall,
                    ),
                    const Spacer(),
                    LiquidBadge(
                      label: threads >= 16 ? 'TURBO' : 'FAST',
                      color: tokens.accent,
                    ),
                  ],
                ),
                Slider(
                  value: threads.toDouble(),
                  min: 1,
                  max: 32,
                  divisions: 31,
                  onChanged: (v) => setSheetState(() => threads = v.round()),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Queue for Scheduled Window'),
                  subtitle: Text(
                    'Starts automatically during off-peak hours',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  value: scheduleLater,
                  onChanged: (v) => setSheetState(() => scheduleLater = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: LiquidGlassButton(
                    label: scheduleLater ? 'Add to Schedule' : 'Start Download',
                    icon: Icons.bolt_rounded,
                    primary: true,
                    onPressed: () async {
                      final raw = urlCtrl.text.trim();
                      if (raw.isEmpty) return;
                      if (raw.startsWith('magnet:')) {
                        await controller.torrentEngine.addMagnet(raw);
                      } else {
                        await controller.downloadEngine.enqueue(
                          url: raw,
                          fileName: nameCtrl.text.trim(),
                          threadCount: threads,
                          scheduleForWindow: scheduleLater,
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ] else if (mode == 1) ...[
                TextField(
                  controller: batchCtrl,
                  maxLines: 4,
                  onChanged: (_) => setSheetState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Batch URLs or Wildcard Patterns',
                    hintText: 'Use [01-12] or [a-z] or paste one URL per line',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Preview: ${expandedUrls.length} URLs ready to queue',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                ...expandedUrls.take(4).map(
                      (u) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• $u',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ),
                    ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: LiquidGlassButton(
                    label: 'Enqueue ${expandedUrls.length} Downloads',
                    icon: Icons.queue_rounded,
                    primary: true,
                    onPressed: expandedUrls.isEmpty
                        ? null
                        : () async {
                            await controller.downloadEngine.enqueueBatch(
                              expandedUrls,
                              threadCount: threads,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                  ),
                ),
              ] else ...[
                TextField(
                  controller: grabberUrlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Webpage URL to Scan for Media & Links',
                    hintText: 'https://example.com/gallery',
                  ),
                ),
                if (grabError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    grabError!,
                    style: Theme.of(ctx)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: tokens.danger),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: LiquidGlassButton(
                    label: grabbing ? 'Scanning Page...' : 'Sniff Page Links',
                    icon: Icons.radar_rounded,
                    primary: true,
                    onPressed: grabbing
                        ? null
                        : () async {
                            setSheetState(() {
                              grabbing = true;
                              grabError = null;
                            });
                            try {
                              final found = await controller.mediaSniffer
                                  .grabPageUrl(grabberUrlCtrl.text.trim());
                              if (found.isEmpty) {
                                setSheetState(() {
                                  grabError =
                                      'No direct media files found on this page.';
                                });
                              } else if (ctx.mounted) {
                                Navigator.pop(ctx);
                              }
                            } catch (e) {
                              setSheetState(() {
                                grabError = e.toString();
                              });
                            } finally {
                              setSheetState(() => grabbing = false);
                            }
                          },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
