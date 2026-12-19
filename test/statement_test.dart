import 'package:dukkanati/domain/calculations.dart';
import 'package:dukkanati/domain/message_templates.dart';
import 'package:dukkanati/domain/statement.dart';
import 'package:dukkanati/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final s = snapshotOf(
    customers: [
      {'id': 'c1', 'name': 'سلمى', 'opening_balance': 10, 'deleted': false},
    ],
    transactions: [
      {
        'id': 'a',
        'customer_id': 'c1',
        'type': 'debt',
        'amount': 100,
        'occurred_at': '2026-01-10T10:00:00Z',
        'voided': false,
      },
      {
        'id': 'b',
        'customer_id': 'c1',
        'type': 'payment',
        'amount': 40,
        'occurred_at': '2026-02-10T10:00:00Z',
        'voided': false,
      },
      {
        'id': 'v',
        'customer_id': 'c1',
        'type': 'debt',
        'amount': 777,
        'occurred_at': '2026-02-11T10:00:00Z',
        'voided': true,
      },
      {
        'id': 'c',
        'customer_id': 'c1',
        'type': 'debt',
        'amount': 5,
        'occurred_at': '2026-02-20T10:00:00Z',
        'voided': false,
      },
    ],
  );

  test('statement previous balance, running balance, voided excluded', () {
    final d = buildStatement(
      s.customers.first,
      s.txByCustomer['c1']!,
      Period(DateTime(2026, 2, 1), DateTime(2026, 3, 1), 'فبراير'),
      s,
    );
    expect(d.previousBalance.cents, 11000); // 10 + 100
    expect(d.lines.length, 2);
    expect(d.lines.first.balance.cents, 7000);
    expect(d.closingBalance.cents, 7500);
    expect(d.totalDebits.cents, 500);
    expect(d.totalCredits.cents, 4000);
  });

  test('closing balance equals ledger balance for all-time statement', () {
    final d = buildStatement(
      s.customers.first,
      s.txByCustomer['c1']!,
      Period.all(),
      s,
    );
    expect(
      d.closingBalance,
      customerBalance(s.customers.first, s.txByCustomer['c1']!),
    );
  });

  group('share tokens', () {
    test('are long, URL-safe and unique', () {
      final tokens = {for (var i = 0; i < 200; i++) generateShareToken()};
      expect(tokens.length, 200);
      for (final t in tokens) {
        expect(t.length, greaterThanOrEqualTo(43));
        expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(t), isTrue);
      }
    });

    test('hash matches the database transform (sha256 hex of utf8)', () {
      expect(
        tokenHash('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('url uses the #s= format of the existing statement page', () {
      expect(statementUrl('TOK'), endsWith('#s=TOK'));
    });
  });

  test('message templates include name, amount and link', () {
    final m = debtReminderMessage(
      customerName: 'سلمى',
      balance: const Money(7500),
      storeName: 'دكاني',
      statementLink: 'https://x/#s=T',
    );
    expect(m, contains('سلمى'));
    expect(m, contains('75.00'));
    expect(m, contains('https://x/#s=T'));
    final noLink = debtReminderMessage(
      customerName: 'سلمى',
      balance: const Money(100),
      storeName: 'دكاني',
    );
    expect(noLink, isNot(contains('http')));
  });
}
