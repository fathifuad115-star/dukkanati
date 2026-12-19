import 'package:flutter/material.dart';

import '../../app.dart';
import '../customers/customers_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../products/products_screen.dart';
import '../sales/pos_screen.dart';
import 'more_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final pages = <Widget>[
      const DashboardScreen(),
      const CustomersScreen(),
      const PosScreen(),
      const ProductsScreen(),
      const MoreScreen(),
    ];
    return Scaffold(
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: _SyncBanner(
              offline: c.offline,
              pending: c.pendingCount,
              failed: c.failedCount,
            ),
          ),
          Expanded(child: pages[_index]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'الرئيسية',
          ),
          const NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'الزبائن',
          ),
          const NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'البيع',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'المنتجات',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: c.failedCount > 0,
              child: const Icon(Icons.apps_outlined),
            ),
            selectedIcon: const Icon(Icons.apps),
            label: 'المزيد',
          ),
        ],
      ),
    );
  }
}

/// Distinguishes: offline / waiting to sync / failed. Hidden when everything is synced.
class _SyncBanner extends StatelessWidget {
  const _SyncBanner({
    required this.offline,
    required this.pending,
    required this.failed,
  });
  final bool offline;
  final int pending;
  final int failed;

  @override
  Widget build(BuildContext context) {
    if (!offline && pending == 0 && failed == 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final parts = <String>[
      if (offline) 'لا يوجد اتصال — تُعرض بيانات محفوظة',
      if (pending > 0)
        '$pending عملية بانتظار المزامنة — الأرصدة والمخزون المعروضة هي آخر قيم مؤكدة من الخادم ولا تشملها بعد',
      if (failed > 0) '$failed عملية فاشلة (راجع المزيد ← مركز المزامنة)',
    ];
    return Material(
      color: failed > 0 ? scheme.errorContainer : scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            Icon(offline ? Icons.cloud_off : Icons.sync_problem, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                parts.join(' • '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
