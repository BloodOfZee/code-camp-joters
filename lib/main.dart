import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'screens/browser_screen.dart';
import 'screens/downloads_screen.dart';
import 'screens/files_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/torrents_screen.dart';
import 'services/app_controller.dart';
import 'theme/liquid_glass_theme.dart';
import 'widgets/liquid_glass.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  runApp(const PrismDmApp());
}

class PrismDmApp extends StatefulWidget {
  const PrismDmApp({super.key, this.controller});

  final AppController? controller;

  @override
  State<PrismDmApp> createState() => _PrismDmAppState();
}

class _PrismDmAppState extends State<PrismDmApp> with WidgetsBindingObserver {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    _controller.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.checkClipboard();
    } else if (state == AppLifecycleState.paused) {
      _controller.persistNow();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'PrismDM',
          debugShowCheckedModeBanner: false,
          theme: LiquidGlassTheme.light(),
          darkTheme: LiquidGlassTheme.dark(),
          themeMode: _controller.themeMode,
          home: _PrismShell(controller: _controller),
        );
      },
    );
  }
}

class _PrismShell extends StatefulWidget {
  const _PrismShell({required this.controller});

  final AppController controller;

  @override
  State<_PrismShell> createState() => _PrismShellState();
}

class _PrismShellState extends State<_PrismShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final activeDownloads = widget.controller.downloadEngine.activeTasks.length;
    final sniffedMedia = widget.controller.mediaSniffer.count;

    final screens = [
      DownloadsScreen(
        controller: widget.controller,
        onOpenAddSheet: () => showAddDownloadSheet(context, widget.controller),
      ),
      BrowserScreen(controller: widget.controller),
      TorrentsScreen(controller: widget.controller),
      FilesScreen(controller: widget.controller),
      SettingsScreen(controller: widget.controller),
    ];

    return LiquidBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: IndexedStack(
          index: _tabIndex,
          children: screens,
        ),
        bottomNavigationBar: LiquidGlassPillNavBar(
          currentIndex: _tabIndex,
          onTap: (i) => setState(() => _tabIndex = i),
          onFabPressed: () => showAddDownloadSheet(context, widget.controller),
          items: [
            LiquidGlassPillNavItem(
              label: 'Downloads',
              icon: Icons.downloading_outlined,
              activeIcon: Icons.downloading_rounded,
              badgeCount: activeDownloads,
            ),
            LiquidGlassPillNavItem(
              label: 'Browser',
              icon: Icons.public_outlined,
              activeIcon: Icons.public_rounded,
              badgeCount: sniffedMedia,
            ),
            const LiquidGlassPillNavItem(
              label: 'Torrents',
              icon: Icons.hub_outlined,
              activeIcon: Icons.hub_rounded,
            ),
            const LiquidGlassPillNavItem(
              label: 'Files',
              icon: Icons.folder_outlined,
              activeIcon: Icons.folder_rounded,
            ),
            const LiquidGlassPillNavItem(
              label: 'Settings',
              icon: Icons.tune_outlined,
              activeIcon: Icons.tune_rounded,
            ),
          ],
        ),
      ),
    );
  }
}
