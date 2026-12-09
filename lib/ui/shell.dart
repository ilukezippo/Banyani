import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../l10n/strings.dart';
import 'accounts/accounts_screen.dart';
import 'contracts/contracts_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'settings/settings_screen.dart';
import 'txns/txn_form.dart';
import 'txns/txns_screen.dart';

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final house = ref.watch(currentHouseProvider);
    final canWrite = ref.watch(canWriteProvider);
    final pages = const [
      DashboardScreen(),
      AccountsScreen(),
      ContractsScreen(),
      TxnsScreen(),
      SettingsScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(house?.name ?? context.t('appName')),
        actions: [
          if (!canWrite)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Chip(
                avatar: const Icon(Icons.visibility, size: 16),
                label: Text(context.t('viewer')),
              ),
            ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButton: canWrite && _tab != 4
          ? FloatingActionButton(
              key: const Key('addTxnFab'),
              tooltip: context.t('newTxn'),
              onPressed: () => openTxnForm(context),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.insights_outlined),
              selectedIcon: const Icon(Icons.insights),
              label: context.t('home')),
          NavigationDestination(
              icon: const Icon(Icons.account_balance_outlined),
              selectedIcon: const Icon(Icons.account_balance),
              label: context.t('accounts')),
          NavigationDestination(
              icon: const Icon(Icons.handshake_outlined),
              selectedIcon: const Icon(Icons.handshake),
              label: context.t('contracts')),
          NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long),
              label: context.t('txns')),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: context.t('settings')),
        ],
      ),
    );
  }
}
