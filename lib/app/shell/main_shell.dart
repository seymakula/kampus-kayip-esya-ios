import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/messages/conversations_provider.dart';

/// Alt menüdeki sekmeler. Sıra, router'daki branch sırasıyla aynı olmalı.
const _destinations = [
  NavigationDestination(
    icon: Icon(Icons.home_outlined),
    selectedIcon: Icon(Icons.home),
    label: 'Ana Sayfa',
  ),
  NavigationDestination(icon: Icon(Icons.search), label: 'Ara'),
  NavigationDestination(
    icon: Icon(Icons.add_circle_outline),
    selectedIcon: Icon(Icons.add_circle),
    label: 'Yeni İlan',
  ),
  NavigationDestination(
    icon: Icon(Icons.chat_bubble_outline),
    selectedIcon: Icon(Icons.chat_bubble),
    label: 'Mesajlar',
  ),
  NavigationDestination(
    icon: Icon(Icons.person_outline),
    selectedIcon: Icon(Icons.person),
    label: 'Profil',
  ),
];

/// Mesajlar sekmesinin sırası; rozeti build içinde eklenir.
const _messagesIndex = 3;

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    // Açık sekmeye tekrar dokununca o sekmenin başına dönülür.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Okunmamış mesajı olan sohbet sayısı (Mesajlar listesiyle aynı veri).
    final unread = ref.watch(unreadConversationCountProvider);
    Widget badged(IconData icon) => Badge(
      isLabelVisible: unread > 0,
      label: Text(unread > 9 ? '9+' : '$unread'),
      child: Icon(icon),
    );
    final messages = NavigationDestination(
      icon: badged(Icons.chat_bubble_outline),
      selectedIcon: badged(Icons.chat_bubble),
      label: 'Mesajlar',
      tooltip: unread == 0 ? 'Mesajlar' : 'Mesajlar, $unread okunmamış sohbet',
    );
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onTap,
        destinations: [
          for (final (i, d) in _destinations.indexed)
            i == _messagesIndex ? messages : d,
        ],
      ),
    );
  }
}
