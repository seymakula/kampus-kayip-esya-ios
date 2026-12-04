import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'claim_providers.dart';
import 'incoming_claims_list.dart';
import 'my_claims_screen.dart';

/// Talepler: gönderdiklerim ve ilanlarıma gelenler.
class ClaimsScreen extends ConsumerWidget {
  const ClaimsScreen({super.key, this.initialTab = 0});

  /// 0: Taleplerim, 1: Gelen talepler.
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingIncomingCountProvider);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Talepler'),
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Taleplerim'),
              Tab(
                child: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  offset: const Offset(14, -4),
                  child: const Text('Gelen talepler'),
                ),
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [MyClaimsList(), IncomingClaimsList()],
        ),
      ),
    );
  }
}
