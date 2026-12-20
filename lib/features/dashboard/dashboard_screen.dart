import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/models.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _mode = 2; // 0 today, 1 last 7 days, 2 this month, 3 custom
  Period? _custom;

  Period _period() {
    final now = DateTime.now();
    switch (_mode) {
      case 0:
        return Period.today(now);
      case 1:
        return Period.last7Days(now);
      case 3:
        return _custom ?? Period.thisMonth(now);
      default:
        return Period.thisMonth(now);
    }
  }

  Future<void> _pickCustom() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (range == null) return;
    setState(() {
      _mode = 3;
      _custom = Period.custom(range.start, range.end);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    final p = _period();
    final m = computeMetrics(s, p);
    final scheme = Theme.of(context).colorScheme;
    final empty =
        s.customers.isEmpty && s.products.isEmpty && s.transactions.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.storeName),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: c.loading ? null : c.sync,
            icon: c.loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: c.sync,
        child: (c.loadError != null && empty)
            ? ListView(
                children: [
                  SizedBox(
                    height: 400,
                    child: ErrorState(message: c.loadError!, onRetry: c.sync),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(Gap.m),
                children: [
                  Wrap(
                    spacing: Gap.s,
                    children: [
                      for (final e in [
                        (0, 'اليوم'),
                        (1, '7 أيام'),
                        (2, 'الشهر'),
                      ])
                        ChoiceChip(
                          label: Text(e.$2),
                          selected: _mode == e.$1,
                          onSelected: (_) => setState(() => _mode = e.$1),
                        ),
                      ChoiceChip(
                        label: Text(_mode == 3 ? p.label : 'مخصص'),
                        selected: _mode == 3,
                        onSelected: (_) => _pickCustom(),
                      ),
                    ],
                  ),
                  if (s.syncedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.s),
                      child: Text(
                        'آخر مزامنة: ${formatDateTime(s.syncedAt!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: Gap.s),
                  if (empty && !c.loading)
                    const SizedBox(
                      height: 240,
                      child: EmptyState(
                        icon: Icons.storefront_outlined,
                        title: 'لا توجد بيانات بعد',
                        subtitle: 'ابدأ بإضافة زبون أو منتج.',
                      ),
                    )
                  else ...[
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: 1.55,
                      mainAxisSpacing: Gap.xs,
                      crossAxisSpacing: Gap.xs,
                      children: [
                        StatCard(
                          label: 'إيراد المبيعات',
                          value: formatMoney(m.salesRevenue),
                          icon: Icons.trending_up,
                          hint: 'بالأصناف، ليس نقدًا',
                        ),
                        StatCard(
                          label: 'النقد المحصّل',
                          value: formatMoney(m.cashCollected),
                          icon: Icons.payments_outlined,
                          hint: 'دفعات الزبائن',
                        ),
                        StatCard(
                          label: 'ديون الزبائن',
                          value: formatMoney(m.receivables),
                          icon: Icons.account_balance_wallet_outlined,
                          color: scheme.error,
                          hint: 'الرصيد الحالي',
                        ),
                        StatCard(
                          label: 'المصروفات',
                          value: formatMoney(m.expenses),
                          icon: Icons.receipt_long_outlined,
                          color: Brand.gold,
                        ),
                        StatCard(
                          label: 'مجمل الربح',
                          value: formatMoney(m.grossProfit),
                          icon: Icons.savings_outlined,
                          hint: 'إيراد − تكلفة',
                        ),
                        StatCard(
                          label: 'صافي الربح (تقديري)',
                          value: formatMoney(m.netProfit),
                          icon: Icons.account_balance_outlined,
                          hint: 'مجمل − مصروفات',
                        ),
                        StatCard(
                          label: 'قيمة المخزون',
                          value: formatMoney(m.inventoryValue),
                          icon: Icons.inventory_2_outlined,
                          hint: 'بالتكلفة',
                        ),
                        StatCard(
                          label: 'رصيد النقد',
                          value: formatMoney(m.cashBalance),
                          icon: Icons.account_balance_wallet,
                          hint: 'تراكمي',
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            label: 'الزبائن',
                            value: '${m.customerCount}',
                            icon: Icons.groups_outlined,
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        Expanded(
                          child: StatCard(
                            label: 'المنتجات',
                            value: '${m.productCount}',
                            icon: Icons.category_outlined,
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        Expanded(
                          child: StatCard(
                            label: 'مخزون منخفض',
                            value: '${m.lowStock.length}',
                            icon: Icons.warning_amber_rounded,
                            color: m.lowStock.isEmpty ? null : scheme.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Gap.s),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'المبيعات اليومية',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: Gap.s),
                          DayBars(data: m.daily),
                        ],
                      ),
                    ),
                    _Recent(
                      title: 'آخر الحركات',
                      items: _recent(s, payments: false),
                    ),
                    _Recent(
                      title: 'آخر الدفعات',
                      items: _recent(s, payments: true),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  List<LedgerTx> _recent(Snapshot s, {required bool payments}) {
    final list =
        s.transactions
            .where((t) => !t.voided && t.isPayment == payments)
            .toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return list.take(5).toList();
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.title, required this.items});
  final String title;
  final List<LedgerTx> items;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).snapshot;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Gap.s),
              child: Text('لا توجد حركات'),
            ),
          for (final t in items)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(s.customerById[t.customerId]?.name ?? '—'),
              subtitle: Text(formatDate(t.occurredAt)),
              trailing: MoneyText(t.amount),
            ),
        ],
      ),
    );
  }
}
