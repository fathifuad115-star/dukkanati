import 'package:dukkanati/core/format.dart';
import 'package:dukkanati/domain/calculations.dart';
import 'package:dukkanati/domain/reports.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

Map<String, dynamic> cust(String id, num opening) => {
  'id': id,
  'name': 'زبون $id',
  'opening_balance': opening,
  'deleted': false,
};
Map<String, dynamic> tx(
  String id,
  String cid,
  String type,
  num amount,
  String at, {
  bool voided = false,
}) => {
  'id': id,
  'customer_id': cid,
  'type': type,
  'amount': amount,
  'occurred_at': at,
  'voided': voided,
};

void main() {
  test('customer balance = opening + debts - payments, voided ignored', () {
    final s = snapshotOf(
      customers: [cust('c1', 100)],
      transactions: [
        tx('t1', 'c1', 'debt', 50, '2026-01-02T10:00:00Z'),
        tx('t2', 'c1', 'payment', 30, '2026-01-03T10:00:00Z'),
        tx('t3', 'c1', 'debt', 999, '2026-01-04T10:00:00Z', voided: true),
      ],
    );
    expect(
      customerBalance(s.customers.first, s.txByCustomer['c1']!).cents,
      12000,
    );
  });

  test('archived customer balance retains history', () {
    final s = snapshotOf(
      customers: [
        {...cust('archived', 100), 'deleted': true},
      ],
      transactions: [
        tx('debt', 'archived', 'debt', 50, '2026-01-02T10:00:00Z'),
      ],
    );

    expect(
      customerBalance(s.customers.single, s.txByCustomer['archived']!).cents,
      15000,
    );
  });

  group('metrics keep revenue, cash and profit separate', () {
    final s = snapshotOf(
      customers: [cust('c1', 0)],
      products: [
        {
          'id': 'p1',
          'name': 'سكر',
          'qty_on_hand': 10,
          'reorder_level': 2,
          'cost_price': 4,
          'sale_price': 6,
          'active': true,
        },
        {
          'id': 'p2',
          'name': 'ملح',
          'qty_on_hand': 1,
          'reorder_level': 2,
          'cost_price': 1,
          'sale_price': 2,
          'active': true,
        },
      ],
      transactions: [
        tx('sale', 'c1', 'debt', 60, '2026-05-10T10:00:00Z'), // 10 x 6
        tx('manual', 'c1', 'debt', 40, '2026-05-11T10:00:00Z'), // no items
        tx('pay', 'c1', 'payment', 25, '2026-05-12T10:00:00Z'),
      ],
      saleItems: [
        {
          'id': 'i1',
          'transaction_id': 'sale',
          'product_id': 'p1',
          'product_name': 'سكر',
          'quantity': 10,
          'unit_price': 6,
          'unit_cost': 4,
        },
      ],
      expenses: [
        {
          'id': 'e1',
          'title': 'كهرباء',
          'category': 'General',
          'amount': 5,
          'incurred_at': '2026-05-12T10:00:00Z',
        },
      ],
      movements: [
        {
          'id': 'm1',
          'product_id': 'p1',
          'movement_type': 'purchase',
          'quantity': 20,
          'unit_cost': 4,
          'occurred_at': '2026-05-01T10:00:00Z',
        },
      ],
      transfers: [
        {
          'id': 'tr1',
          'sender_name': 'أحمد',
          'amount': 10,
          'occurred_at': '2026-05-13T10:00:00Z',
          'voided': false,
        },
        {
          'id': 'tr2',
          'sender_name': 'ملغاة',
          'amount': 500,
          'occurred_at': '2026-05-13T10:00:00Z',
          'voided': true,
        },
      ],
    );
    final p = Period(DateTime(2026, 5, 1), DateTime(2026, 6, 1), 'مايو');
    final m = computeMetrics(s, p);

    test('revenue counts only itemized sales; manual debts are separate', () {
      expect(m.salesRevenue.cents, 6000);
      expect(m.otherDebts.cents, 4000);
    });
    test('cash collected is payments only, not credit sales', () {
      expect(m.cashCollected.cents, 2500);
      expect(m.transfersReceived.cents, 1000);
    });
    test('COGS, gross and net profit', () {
      expect(m.cogs.cents, 4000);
      expect(m.grossProfit.cents, 2000);
      expect(m.netProfit.cents, 1500);
    });
    test('purchases are not operating expenses', () {
      expect(m.purchases.cents, 8000);
      expect(m.expenses.cents, 500);
    });
    test('receivables, inventory value and low stock', () {
      expect(m.receivables.cents, 7500);
      expect(m.inventoryValue.cents, 4100); // 10*4 + 1*1
      expect(m.lowStock.map((p) => p.id), ['p2']);
    });
    test('dashboard and debt report include positive archived balances', () {
      final balances = snapshotOf(
        customers: [
          cust('active-positive', 100),
          {...cust('archived-positive', 50), 'deleted': true},
          {...cust('archived-zero', 25), 'deleted': true},
          {...cust('archived-negative', 10), 'deleted': true},
        ],
        transactions: [
          tx(
            'active-debt',
            'active-positive',
            'debt',
            20,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'active-payment',
            'active-positive',
            'payment',
            5,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'archived-positive-debt',
            'archived-positive',
            'debt',
            10,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'archived-positive-payment',
            'archived-positive',
            'payment',
            20,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'archived-zero-debt',
            'archived-zero',
            'debt',
            5,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'archived-zero-payment',
            'archived-zero',
            'payment',
            30,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'archived-negative-payment',
            'archived-negative',
            'payment',
            20,
            '2026-05-10T10:00:00Z',
          ),
          tx(
            'cancelled-debit',
            'archived-positive',
            'debt',
            900,
            '2026-05-10T10:00:00Z',
            voided: true,
          ),
          tx(
            'cancelled-payment',
            'archived-positive',
            'payment',
            800,
            '2026-05-10T10:00:00Z',
            voided: true,
          ),
        ],
      );
      final metrics = computeMetrics(balances, p);
      final report = buildReport(ReportKind.debts, balances, p);

      expect(metrics.receivables.cents, 15500);
      expect(totalReceivables(balances).cents, 15500);
      expect(report.summary.last.value, formatMoney(metrics.receivables));
      expect(
        report.rows.map((row) => row.first).toSet(),
        {'زبون active-positive', 'زبون archived-positive'},
      );
      expect(
        customerBalance(
          balances.customerById['archived-positive']!,
          balances.txByCustomer['archived-positive']!,
        ).cents,
        4000,
      );
      expect(
        customerBalance(
          balances.customerById['archived-zero']!,
          balances.txByCustomer['archived-zero']!,
        ).cents,
        0,
      );
      expect(
        customerBalance(
          balances.customerById['archived-negative']!,
          balances.txByCustomer['archived-negative']!,
        ).cents,
        -1000,
      );
    });
    test('legacy cash rule: payments + transfers - purchases - expenses', () {
      expect(cashBalance(s).cents, 2500 + 1000 - 8000 - 500);
    });
    test('period filter excludes other months', () {
      final other = computeMetrics(
        s,
        Period(DateTime(2026, 6, 1), DateTime(2026, 7, 1), 'يونيو'),
      );
      expect(other.salesRevenue.isZero, isTrue);
      expect(other.cashCollected.isZero, isTrue);
    });
  });
}
