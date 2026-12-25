import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/download_models.dart';
import '../services/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/liquid_glass.dart';

enum _SortOrder { newest, largest, name }

class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  FileCategory? _selectedCategory;
  _SortOrder _sortOrder = _SortOrder.newest;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    final allFiles = widget.controller.downloadEngine.tasks;

    // Storage breakdown per FileCategory
    final categoryTotals = <FileCategory, int>{};
    final categoryCounts = <FileCategory, int>{};
    int grandTotalBytes = 0;

    for (final t in allFiles) {
      final sz = math.max(0, t.totalBytes > 0 ? t.totalBytes : t.downloadedBytes);
      categoryTotals[t.category] = (categoryTotals[t.category] ?? 0) + sz;
      categoryCounts[t.category] = (categoryCounts[t.category] ?? 0) + 1;
      grandTotalBytes += sz;
    }

    final filtered = allFiles.where((t) {
      if (_selectedCategory != null && t.category != _selectedCategory) {
        return false;
      }
      if (_query.isNotEmpty &&
          !t.fileName.toLowerCase().contains(_query.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    switch (_sortOrder) {
      case _SortOrder.newest:
        filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case _SortOrder.largest:
        filtered.sort((a, b) => b.totalBytes.compareTo(a.totalBytes));
        break;
      case _SortOrder.name:
        filtered.sort(
          (a, b) => a.fileName.toLowerCase().compareTo(b.fileName.toLowerCase()),
        );
        break;
    }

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
                Text(
                  'Smart Vault & Files',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  'Auto-sorted storage categories in /PrismDM',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),

                // Storage Breakdown Liquid Glass Card
                LiquidGlassSurface(
                  borderRadius: 26,
                  elevated: true,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            formatBytes(grandTotalBytes),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const Spacer(),
                          LiquidBadge(
                            label: '${allFiles.length} Files',
                            color: tokens.accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          height: 12,
                          child: grandTotalBytes <= 0
                              ? Container(color: tokens.divider)
                              : Row(
                                  children: FileCategory.values.map((cat) {
                                    final bytes = categoryTotals[cat] ?? 0;
                                    if (bytes <= 0) {
                                      return const SizedBox.shrink();
                                    }
                                    return Expanded(
                                      flex: math.max(
                                        1,
                                        ((bytes / grandTotalBytes) * 1000)
                                            .round(),
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 1.5),
                                        color: cat.accentColor(tokens.isDark),
                                      ),
                                    );
                                  }).toList(),
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: FileCategory.values.length + 1,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            if (idx == 0) {
                              final selected = _selectedCategory == null;
                              return _CategoryOrbTile(
                                label: 'All',
                                count: allFiles.length,
                                icon: Icons.apps_rounded,
                                color: tokens.accent,
                                selected: selected,
                                onTap: () =>
                                    setState(() => _selectedCategory = null),
                              );
                            }
                            final cat = FileCategory.values[idx - 1];
                            return _CategoryOrbTile(
                              label: cat.label,
                              count: categoryCounts[cat] ?? 0,
                              icon: cat.icon,
                              color: cat.accentColor(tokens.isDark),
                              selected: _selectedCategory == cat,
                              onTap: () => setState(
                                () => _selectedCategory =
                                    _selectedCategory == cat ? null : cat,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Search & Sort Controls
                Row(
                  children: [
                    Expanded(
                      child: LiquidGlassSurface(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: TextField(
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: 'Search downloaded files...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            icon: Icon(
                              Icons.search_rounded,
                              size: 19,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    LiquidGlassSurface(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<_SortOrder>(
                          value: _sortOrder,
                          borderRadius: BorderRadius.circular(18),
                          items: const [
                            DropdownMenuItem(
                              value: _SortOrder.newest,
                              child: Text('Newest'),
                            ),
                            DropdownMenuItem(
                              value: _SortOrder.largest,
                              child: Text('Largest'),
                            ),
                            DropdownMenuItem(
                              value: _SortOrder.name,
                              child: Text('A–Z'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _sortOrder = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
          sliver: SliverList.separated(
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final f = filtered[index];
              final color = f.category.accentColor(tokens.isDark);
              return LiquidGlassSurface(
                borderRadius: 22,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: color.withValues(alpha: 0.16),
                      ),
                      child: Icon(f.category.icon, color: color, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${f.category.subfolder} • ${formatBytes(f.totalBytes > 0 ? f.totalBytes : f.downloadedBytes)} • ${f.status.name}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy path',
                      icon: Icon(Icons.copy_rounded,
                          size: 18, color: tokens.textSecondary),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: f.savePath));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied ${f.savePath}')),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      icon: Icon(Icons.delete_outline_rounded,
                          size: 19, color: tokens.danger),
                      onPressed: () => widget.controller.downloadEngine
                          .removeTask(f.id, deleteFile: true),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryOrbTile extends StatelessWidget {
  const _CategoryOrbTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = LiquidGlassTokens.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 78,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected
              ? color.withValues(alpha: tokens.isDark ? 0.28 : 0.18)
              : tokens.glassFillSubtle,
          border: Border.all(
            color: selected ? color : tokens.divider,
            width: selected ? 1.4 : 0.9,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: tokens.textPrimary,
                  ),
            ),
            Text(
              '$count',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10.5,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
