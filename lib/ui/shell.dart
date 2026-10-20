import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';

import 'about_screen.dart';
import 'app.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'library_screen.dart';

enum AppTab { home, library, history, about }

/// Bottom-tab shell. Only the open tab is built, so History and the
/// recent-scans list on Home reload every time they are opened.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  AppTab _tab = AppTab.home;

  void _go(AppTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      body: switch (_tab) {
        AppTab.home => HomeScreen(onOpenTab: _go),
        AppTab.library => const LibraryScreen(),
        AppTab.history => const HistoryScreen(),
        AppTab.about => const AboutScreen(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (i) => _go(AppTab.values[i]),
        destinations: [
          NavigationDestination(
              icon: const Icon(IconlyLight.home), selectedIcon: const Icon(IconlyBold.home), label: s.t('nav_home')),
          NavigationDestination(
              icon: const Icon(IconlyLight.document),
              selectedIcon: const Icon(IconlyBold.document),
              label: s.t('nav_library')),
          NavigationDestination(
              icon: const Icon(IconlyLight.timeCircle),
              selectedIcon: const Icon(IconlyBold.timeCircle),
              label: s.t('nav_history')),
          NavigationDestination(
              icon: const Icon(IconlyLight.infoCircle),
              selectedIcon: const Icon(IconlyBold.infoCircle),
              label: s.t('nav_about')),
        ],
      ),
    );
  }
}
