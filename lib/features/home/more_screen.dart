import 'package:flutter/material.dart';

import '../../app.dart';
import '../expenses/expenses_screen.dart';
import '../inventory/inventory_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/sync_center_screen.dart';
import '../transfers/transfers_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    Widget tile(
      IconData icon,
      String title,
      Widget page, {
      String? subtitle,
      Widget? trailing,
    }) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: trailing ?? const Icon(Icons.chevron_left),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => page)),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(
        children: [
          tile(
            Icons.warehouse_outlined,
            'المخزون والحركات',
            const InventoryScreen(),
          ),
          tile(
            Icons.receipt_long_outlined,
            'المصروفات',
            const ExpensesScreen(),
          ),
          tile(Icons.south_west, 'الحوالات الواردة', const TransfersScreen()),
          tile(Icons.insights_outlined, 'التقارير', const ReportsScreen()),
          tile(
            Icons.sync,
            'مركز المزامنة',
            const SyncCenterScreen(),
            subtitle: '${c.pendingCount} بانتظار • ${c.failedCount} فاشلة',
          ),
          tile(Icons.settings_outlined, 'الإعدادات', const SettingsScreen()),
        ],
      ),
    );
  }
}
