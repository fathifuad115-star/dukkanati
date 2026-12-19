import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/pdf_actions.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/reports.dart';
import '../../pdf/pdf_builder.dart';
import '../products/products_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String? _type; // null = all

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    final m = computeMetrics(s, Period.all());
    final moves =
        s.movements.where((x) => _type == null || x.type == _type).toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return Scaffold(
      appBar: AppBar(
        title: const Text('المخزون'),
        actions: [
          IconButton(
            tooltip: 'تقرير المخزون PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => offerPdf(
              context,
              () => reportPdf(
                buildReport(ReportKind.inventory, s, Period.all()),
                s.storeName,
              ),
              'inventory',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'قيمة المخزون',
                  value: formatMoney(m.inventoryValue),
                  icon: Icons.inventory_2_outlined,
                  hint: 'بالتكلفة المتوسطة',
                ),
              ),
              const SizedBox(width: Gap.xs),
              Expanded(
                child: StatCard(
                  label: 'منخفض / نافد',
                  value: '${m.lowStock.length}',
                  icon: Icons.warning_amber_rounded,
                ),
              ),
            ],
          ),
          const BlockedNote(
            'خصم المخزون اليدوي والتسوية/الجرد غير مدعومة: لا توجد دالة قاعدة بيانات لها وقيد الحركات يمنع الكميات السالبة.',
          ),
          if (m.lowStock.isNotEmpty) ...[
            Text(
              'تنبيهات المخزون المنخفض',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final p in m.lowStock)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: productImage(p, 40),
                title: Text(p.name),
                subtitle: Text(
                  'المتبقي ${formatQty(p.qty)} • الحد ${formatQty(p.reorderLevel)}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.add_shopping_cart),
                  onPressed: () => showPurchaseSheet(context, p),
                ),
              ),
          ],
          const SizedBox(height: Gap.s),
          Text('حركات المخزون', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: Gap.s,
            children: [
              for (final e in [
                (null, 'الكل'),
                ('purchase', 'شراء'),
                ('sale', 'بيع'),
                ('adjustment', 'تسوية'),
              ])
                ChoiceChip(
                  label: Text(e.$2),
                  selected: _type == e.$1,
                  onSelected: (_) => setState(() => _type = e.$1),
                ),
            ],
          ),
          if (moves.isEmpty)
            const SizedBox(
              height: 120,
              child: EmptyState(icon: Icons.swap_vert, title: 'لا توجد حركات'),
            ),
          for (final x in moves.take(200))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                '${movementLabel(x)} — ${s.productById[x.productId]?.name ?? '—'}',
              ),
              subtitle: Text(
                '${formatDateTime(x.occurredAt)} • تكلفة ${formatMoney(x.unitCost)}',
              ),
              trailing: Text(
                '${x.type == 'sale' ? '−' : '+'}${formatQty(x.quantity)}',
                textDirection: TextDirection.ltr,
              ),
            ),
        ],
      ),
    );
  }
}
