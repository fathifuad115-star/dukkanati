import '../core/format.dart';
import '../core/money.dart';
import 'calculations.dart';
import 'models.dart';

final class ReportData {
  ReportData({
    required this.title,
    required this.summary,
    required this.headers,
    required this.rows,
  });
  final String title;
  final List<MapEntry<String, String>> summary;
  final List<String> headers;
  final List<List<String>> rows;
}

enum ReportKind {
  sales('المبيعات'),
  collections('التحصيلات'),
  debts('ديون الزبائن'),
  purchases('المشتريات'),
  inventory('المخزون'),
  expenses('المصروفات'),
  profit('الأرباح'),
  cashFlow('التدفق النقدي'),
  products('أداء المنتجات'),
  customers('نشاط الزبائن');

  const ReportKind(this.label);
  final String label;
}

String _m(Money m) => formatMoney(m);
MapEntry<String, String> _s(String k, String v) => MapEntry(k, v);

ReportData buildReport(ReportKind kind, Snapshot s, Period p) {
  final name = (String id) => s.customerById[id]?.name ?? '—';
  switch (kind) {
    case ReportKind.sales:
      {
        final rows = <List<String>>[];
        var total = const Money.zero();
        final txs =
            s.transactions
                .where(
                  (t) => !t.voided && !t.isPayment && p.contains(t.occurredAt),
                )
                .toList()
              ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
        for (final t in txs) {
          total += t.amount;
          final items = s.itemsByTx[t.id] ?? const <SaleItem>[];
          rows.add([
            formatDateTime(t.occurredAt),
            name(t.customerId),
            items.isEmpty
                ? (t.description ?? 'دين')
                : items
                      .map((i) => '${i.productName}×${formatQty(i.quantity)}')
                      .join('، '),
            _m(t.amount),
          ]);
        }
        return ReportData(
          title: 'تقرير المبيعات والديون المسجلة',
          summary: [
            _s('الفترة', p.label),
            _s('إجمالي القيود المدينة', _m(total)),
            _s('ملاحظة', 'المبيعات الآجلة ليست نقدًا محصّلًا'),
          ],
          headers: ['التاريخ', 'الزبون', 'التفاصيل', 'المبلغ'],
          rows: rows,
        );
      }
    case ReportKind.collections:
      {
        final rows = <List<String>>[];
        var total = const Money.zero();
        final txs =
            s.transactions
                .where(
                  (t) => !t.voided && t.isPayment && p.contains(t.occurredAt),
                )
                .toList()
              ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
        for (final t in txs) {
          total += t.amount;
          rows.add([
            formatDateTime(t.occurredAt),
            name(t.customerId),
            t.description ?? 'دفعة',
            _m(t.amount),
          ]);
        }
        return ReportData(
          title: 'تقرير التحصيلات',
          summary: [_s('الفترة', p.label), _s('إجمالي المحصّل', _m(total))],
          headers: ['التاريخ', 'الزبون', 'البيان', 'المبلغ'],
          rows: rows,
        );
      }
    case ReportKind.debts:
      {
        final balances = allBalances(s);
        final list =
            s.customers.where((c) => balances[c.id]!.isPositive).toList()
              ..sort((a, b) => balances[b.id]!.compareTo(balances[a.id]!));
        var total = const Money.zero();
        for (final c in list) {
          total += balances[c.id]!;
        }
        return ReportData(
          title: 'تقرير ديون الزبائن (الرصيد الحالي)',
          summary: [
            _s('عدد المدينين', '${list.length}'),
            _s('إجمالي الديون', _m(total)),
          ],
          headers: ['الزبون', 'الهاتف', 'الرصيد'],
          rows: [
            for (final c in list) [c.name, c.phone ?? '—', _m(balances[c.id]!)],
          ],
        );
      }
    case ReportKind.purchases:
      {
        var total = const Money.zero();
        final rows = <List<String>>[];
        final list =
            s.movements
                .where((m) => m.type == 'purchase' && p.contains(m.occurredAt))
                .toList()
              ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
        for (final m in list) {
          final line = m.unitCost.timesQuantity(m.quantity);
          total += line;
          rows.add([
            formatDateTime(m.occurredAt),
            s.productById[m.productId]?.name ?? '—',
            formatQty(m.quantity),
            _m(m.unitCost),
            _m(line),
          ]);
        }
        return ReportData(
          title: 'تقرير المشتريات (حركات المخزون)',
          summary: [
            _s('الفترة', p.label),
            _s('إجمالي المشتريات', _m(total)),
            _s('ملاحظة', 'لا توجد فواتير موردين في قاعدة البيانات الحالية'),
          ],
          headers: ['التاريخ', 'المنتج', 'الكمية', 'تكلفة الوحدة', 'الإجمالي'],
          rows: rows,
        );
      }
    case ReportKind.inventory:
      {
        final active = s.products.where((x) => x.active).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        var total = const Money.zero();
        for (final x in active) {
          total += x.stockValue;
        }
        return ReportData(
          title: 'تقرير المخزون',
          summary: [
            _s('عدد المنتجات', '${active.length}'),
            _s('قيمة المخزون (بالتكلفة)', _m(total)),
            _s('منتجات منخفضة', '${active.where((x) => x.lowStock).length}'),
          ],
          headers: ['المنتج', 'الكمية', 'التكلفة', 'القيمة', 'الحالة'],
          rows: [
            for (final x in active)
              [
                x.name,
                '${formatQty(x.qty)} ${x.unit}',
                _m(x.cost),
                _m(x.stockValue),
                x.lowStock ? 'منخفض' : 'جيد',
              ],
          ],
        );
      }
    case ReportKind.expenses:
      {
        var total = const Money.zero();
        final list = s.expenses.where((e) => p.contains(e.incurredAt)).toList()
          ..sort((a, b) => a.incurredAt.compareTo(b.incurredAt));
        for (final e in list) {
          total += e.amount;
        }
        return ReportData(
          title: 'تقرير المصروفات',
          summary: [_s('الفترة', p.label), _s('إجمالي المصروفات', _m(total))],
          headers: ['التاريخ', 'البند', 'الفئة', 'المبلغ'],
          rows: [
            for (final e in list)
              [formatDate(e.incurredAt), e.title, e.category, _m(e.amount)],
          ],
        );
      }
    case ReportKind.profit:
      {
        final x = computeMetrics(s, p);
        return ReportData(
          title: 'تقرير الأرباح',
          summary: [_s('الفترة', p.label)],
          headers: ['البند', 'المبلغ'],
          rows: [
            ['إيراد المبيعات (بالأصناف)', _m(x.salesRevenue)],
            ['تكلفة البضاعة المباعة', _m(x.cogs)],
            ['مجمل الربح', _m(x.grossProfit)],
            ['المصروفات التشغيلية', _m(x.expenses)],
            ['صافي الربح (تقديري)', _m(x.netProfit)],
            ['ديون بدون أصناف (غير محسوبة كإيراد)', _m(x.otherDebts)],
          ],
        );
      }
    case ReportKind.cashFlow:
      {
        final x = computeMetrics(s, p);
        final inflow = x.cashCollected + x.transfersReceived;
        final outflow = x.purchases + x.expenses;
        return ReportData(
          title: 'تقرير التدفق النقدي',
          summary: [
            _s('الفترة', p.label),
            _s('صافي التدفق', _m(inflow - outflow)),
            _s('رصيد النقد التراكمي', _m(x.cashBalance)),
          ],
          headers: ['البند', 'المبلغ'],
          rows: [
            ['دفعات الزبائن', _m(x.cashCollected)],
            ['حوالات واردة', _m(x.transfersReceived)],
            ['مشتريات المخزون', _m(-x.purchases)],
            ['المصروفات', _m(-x.expenses)],
          ],
        );
      }
    case ReportKind.products:
      {
        final qty = <String, num>{};
        final rev = <String, Money>{};
        final prof = <String, Money>{};
        final names = <String, String>{};
        for (final i in s.saleItems) {
          final tx = s.txById[i.transactionId];
          if (tx == null || tx.voided || !p.contains(tx.occurredAt)) continue;
          final key = i.productId ?? i.productName;
          names[key] = i.productName;
          qty[key] = (qty[key] ?? 0) + i.quantity;
          rev[key] = (rev[key] ?? const Money.zero()) + i.lineTotal;
          prof[key] =
              (prof[key] ?? const Money.zero()) + (i.lineTotal - i.lineCost);
        }
        final keys = qty.keys.toList()
          ..sort((a, b) => rev[b]!.compareTo(rev[a]!));
        return ReportData(
          title: 'تقرير أداء المنتجات',
          summary: [
            _s('الفترة', p.label),
            _s('عدد المنتجات المباعة', '${keys.length}'),
          ],
          headers: ['المنتج', 'الكمية', 'الإيراد', 'الربح'],
          rows: [
            for (final k in keys)
              [names[k]!, formatQty(qty[k]!), _m(rev[k]!), _m(prof[k]!)],
          ],
        );
      }
    case ReportKind.customers:
      {
        final balances = allBalances(s);
        final rows = <List<String>>[];
        for (final c in s.customers) {
          var debts = const Money.zero();
          var pays = const Money.zero();
          for (final t in s.txByCustomer[c.id] ?? const <LedgerTx>[]) {
            if (t.voided || !p.contains(t.occurredAt)) continue;
            if (t.isPayment) {
              pays += t.amount;
            } else {
              debts += t.amount;
            }
          }
          if (debts.isZero && pays.isZero) continue;
          rows.add([c.name, _m(debts), _m(pays), _m(balances[c.id]!)]);
        }
        return ReportData(
          title: 'تقرير نشاط الزبائن',
          summary: [_s('الفترة', p.label), _s('زبائن نشطون', '${rows.length}')],
          headers: ['الزبون', 'مشتريات/ديون', 'دفعات', 'الرصيد الحالي'],
          rows: rows,
        );
      }
  }
}
