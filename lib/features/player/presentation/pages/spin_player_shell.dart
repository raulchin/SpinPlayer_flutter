import 'package:flutter/material.dart';

import '../../../../features/playlists/presentation/pages/playlists_page.dart';
import '../widgets/dj_bottom_navigation.dart';
import 'home_page.dart';

class SpinPlayerShell extends StatefulWidget {
  const SpinPlayerShell({super.key});

  @override
  State<SpinPlayerShell> createState() => _SpinPlayerShellState();
}

class _SpinPlayerShellState extends State<SpinPlayerShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(onOpenPlaylists: () => setState(() => _selectedIndex = 1)),
      const PlaylistsPage(),
      const _PlaceholderPage(title: 'Explorar'),
      const _PlaceholderPage(title: 'Ajustes'),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: DjBottomNavigation(
        selectedIndex: _selectedIndex,
        onSelected: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        title,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
      ),
    );
  }
}
