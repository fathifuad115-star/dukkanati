import '../core/format.dart';
import '../core/money.dart';
import 'models.dart';

/// Half-open period [start, end).
final class Period {
  const Period(this.start, this.end, this.label);
  final DateTime start;
  final DateTime end;
  final String label;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  static Period today(DateTime now) {
    final s = dayStart(now);
    return Period(s, s.add(const Duration(days: 1)), 'اليوم');
  }

  static Period last7Days(DateTime now) {
    final e = dayStart(now).add(const Duration(days: 1));
    return Period(e.subtract(const Duration(days: 7)), e, 'آخر 7 أيام');
  }

  static Period thisMonth(DateTime now) => Period(
    DateTime(now.year, now.month),
    DateTime(now.year, now.month + 1),
    'هذا الشهر',
  );

  static Period custom(DateTime from, DateTime to) => Period(
    dayStart(from),
    dayStart(to).add(const Duration(days: 1)),
    '${formatDate(from)} → ${formatDate(to)}',
  );

  static Period all() => Period(DateTime(2000), DateTime(2100), 'كل الفترات');
}

/// Customer balance = opening + debts − payments (voided entries ignored).
/// Matches the legacy ledger rule.
Money customerBalance(Customer c, Iterable<LedgerTx> txs) {
  var balance = c.openingBalance;
  for (final t in txs) {
    if (t.voided) continue;
    balance = t.isPayment ? balance - t.amount : balance + t.amount;
  }
  return balance;
}

Map<String, Money> allBalances(Snapshot s) => {
  for (final c in s.customers)
    c.id: customerBalance(c, s.txByCustomer[c.id] ?? const []),
};

/// Current store receivables: sum positive balances for all customers,
/// including archived customers whose historical debt remains outstanding.
Money totalReceivables(Snapshot s) {
  final balances = allBalances(s);
  var total = const Money.zero();
  for (final balance in balances.values) {
    if (balance.isPositive) total += balance;
  }
  return total;
}

/// Legacy cash rule: payments + incoming transfers − purchases − expenses.
/// Opening cash is intentionally NOT included (same as legacy).
Money cashBalance(Snapshot s) {
  var cash = const Money.zero();
  for (final t in s.transactions) {
    if (t.isPayment && !t.voided) cash += t.amount;
  }
  for (final m in s.movements) {
    if (m.type == 'purchase') cash -= m.unitCost.timesQuantity(m.quantity);
  }
  for (final e in s.expenses) {
    cash -= e.amount;
  }
  for (final t in s.transfers) {
    if (!t.voided) cash += t.amount;
  }
  return cash;
}

final class Metrics {
  Metrics({
    required this.salesRevenue,
    required this.otherDebts,
    required this.cashCollected,
    required this.transfersReceived,
    required this.expenses,
    required this.purchases,
    required this.cogs,
    required this.grossProfit,
    required this.netProfit,
    required this.receivables,
    required this.inventoryValue,
    required this.cashBalance,
    required this.customerCount,
    required this.productCount,
    required this.lowStock,
    required this.daily,
  });

  /// Itemized sales (quantity × price snapshot) in the period. NOT cash.
  final Money salesRevenue;

  /// Debt entries without items (manual debts, "additional amount"). Not revenue.
  final Money otherDebts;

  /// Customer payments received in the period.
  final Money cashCollected;
  final Money transfersReceived;
  final Money expenses;

  /// Stock purchases (inventory), kept separate from operating expenses.
  final Money purchases;

  /// Cost of goods sold = Σ qty × unit_cost snapshot of itemized sales.
  final Money cogs;
  final Money grossProfit;

  /// Gross profit − operating expenses (purchases excluded: they are inventory).
  final Money netProfit;

  /// All-time: Σ positive customer balances.
  final Money receivables;
  final Money inventoryValue;

  /// All-time legacy cash rule.
  final Money cashBalance;
  final int customerCount;
  final int productCount;
  final List<Product> lowStock;
  final List<MapEntry<DateTime, Money>> daily;
}

Metrics computeMetrics(Snapshot s, Period p) {
  var revenue = const Money.zero();
  var cogs = const Money.zero();
  var debtsTotal = const Money.zero();
  final perDay = <DateTime, Money>{};

  for (final t in s.transactions) {
    if (t.voided || t.isPayment || !p.contains(t.occurredAt)) continue;
    debtsTotal += t.amount;
    final items = s.itemsByTx[t.id];
    if (items == null || items.isEmpty) continue;
    var txRevenue = const Money.zero();
    for (final i in items) {
      txRevenue += i.lineTotal;
      cogs += i.lineCost;
    }
    revenue += txRevenue;
    final day = dayStart(t.occurredAt);
    perDay[day] = (perDay[day] ?? const Money.zero()) + txRevenue;
  }

  var collected = const Money.zero();
  for (final t in s.transactions) {
    if (t.isPayment && !t.voided && p.contains(t.occurredAt))
      collected += t.amount;
  }
  var transfers = const Money.zero();
  for (final t in s.transfers) {
    if (!t.voided && p.contains(t.occurredAt)) transfers += t.amount;
  }
  var expenses = const Money.zero();
  for (final e in s.expenses) {
    if (p.contains(e.incurredAt)) expenses += e.amount;
  }
  var purchases = const Money.zero();
  for (final m in s.movements) {
    if (m.type == 'purchase' && p.contains(m.occurredAt)) {
      purchases += m.unitCost.timesQuantity(m.quantity);
    }
  }

  final receivables = totalReceivables(s);
  var inventoryValue = const Money.zero();
  for (final pr in s.products) {
    if (pr.active) inventoryValue += pr.stockValue;
  }

  // Daily series: last 31 days of the period (end exclusive), zero-filled.
  final days = <MapEntry<DateTime, Money>>[];
  var cursor = p.end.subtract(const Duration(days: 1));
  cursor = dayStart(cursor);
  for (var i = 0; i < 31 && !cursor.isBefore(p.start); i++) {
    days.add(MapEntry(cursor, perDay[cursor] ?? const Money.zero()));
    cursor = cursor.subtract(const Duration(days: 1));
  }

  final gross = revenue - cogs;
  return Metrics(
    salesRevenue: revenue,
    otherDebts: debtsTotal - revenue,
    cashCollected: collected,
    transfersReceived: transfers,
    expenses: expenses,
    purchases: purchases,
    cogs: cogs,
    grossProfit: gross,
    netProfit: gross - expenses,
    receivables: receivables,
    inventoryValue: inventoryValue,
    cashBalance: cashBalance(s),
    customerCount: s.customers.where((c) => !c.archived).length,
    productCount: s.products.where((x) => x.active).length,
    lowStock: s.products.where((x) => x.lowStock).toList(),
    daily: days.reversed.toList(),
  );
}
