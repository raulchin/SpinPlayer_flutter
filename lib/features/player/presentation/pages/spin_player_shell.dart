import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../features/playlists/presentation/pages/playlists_page.dart';
import '../../../library/presentation/pages/library_page.dart';
import '../widgets/dj_bottom_navigation.dart';
import 'home_page.dart';
import 'settings_page.dart';

class SpinPlayerShell extends StatefulWidget {
  const SpinPlayerShell({super.key});

  @override
  State<SpinPlayerShell> createState() => _SpinPlayerShellState();
}

class _SpinPlayerShellState extends State<SpinPlayerShell> {
  static const _appControlChannel = MethodChannel(
    'com.djdev.spinplayer/app_control',
  );

  int _selectedIndex = 0;
  late final List<Widget?> _pages;

  @override
  void initState() {
    super.initState();
    _pages = List<Widget?>.filled(4, null);
    _pages[0] = HomePage(onOpenPlaylists: () => _selectPage(1));
  }

  void _selectPage(int index) {
    _pages[index] ??= switch (index) {
      0 => HomePage(onOpenPlaylists: () => _selectPage(1)),
      1 => const PlaylistsPage(),
      2 => const LibraryPage(),
      _ => const SettingsPage(),
    };
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_selectedIndex != 0) {
          _selectPage(0);
          return;
        }
        try {
          await _appControlChannel.invokeMethod<void>('moveToBack');
        } on PlatformException {
          await SystemChannels.platform
              .invokeMethod<void>('SystemNavigator.pop');
        }
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _selectedIndex,
          children: [
            for (var index = 0; index < _pages.length; index++)
              TickerMode(
                enabled: index == _selectedIndex,
                child: _pages[index] ?? const SizedBox.shrink(),
              ),
          ],
        ),
        bottomNavigationBar: DjBottomNavigation(
          selectedIndex: _selectedIndex,
          onSelected: _selectPage,
        ),
      ),
    );
  }
}
