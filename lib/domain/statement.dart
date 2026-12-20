import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../core/config.dart';
import '../core/money.dart';
import 'calculations.dart';
import 'models.dart';

final class StatementLine {
  StatementLine({
    required this.date,
    required this.description,
    required this.debit,
    required this.credit,
    required this.balance,
  });
  final DateTime date;
  final String description;
  final Money debit;
  final Money credit;
  final Money balance;
}

final class StatementData {
  StatementData({
    required this.customer,
    required this.period,
    required this.previousBalance,
    required this.lines,
    required this.closingBalance,
    required this.totalDebits,
    required this.totalCredits,
  });
  final Customer customer;
  final Period period;
  final Money previousBalance;
  final List<StatementLine> lines;
  final Money closingBalance;
  final Money totalDebits;
  final Money totalCredits;
}

/// Account statement for one customer. Voided entries are excluded (the same
/// rule as the public `statement()` RPC). No "adjustment" type exists in the
/// current schema, so none is shown.
StatementData buildStatement(
  Customer customer,
  List<LedgerTx> txs,
  Period period,
  Snapshot snapshot,
) {
  final live = txs.where((t) => !t.voided).toList()
    ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
  var running = customer.openingBalance;
  for (final t in live.where((t) => t.occurredAt.isBefore(period.start))) {
    running = t.isPayment ? running - t.amount : running + t.amount;
  }
  final previous = running;
  var debits = const Money.zero();
  var credits = const Money.zero();
  final lines = <StatementLine>[];
  for (final t in live.where((t) => period.contains(t.occurredAt))) {
    running = t.isPayment ? running - t.amount : running + t.amount;
    if (t.isPayment) {
      credits += t.amount;
    } else {
      debits += t.amount;
    }
    final items = snapshot.itemsByTx[t.id] ?? const <SaleItem>[];
    final base = t.description ?? (t.isPayment ? 'دفعة' : 'دين');
    final detail = items.isEmpty
        ? base
        : '$base (${items.map((i) => '${i.productName}×${_q(i.quantity)}').join('، ')})';
    lines.add(
      StatementLine(
        date: t.occurredAt,
        description: detail,
        debit: t.isPayment ? const Money.zero() : t.amount,
        credit: t.isPayment ? t.amount : const Money.zero(),
        balance: running,
      ),
    );
  }
  return StatementData(
    customer: customer,
    period: period,
    previousBalance: previous,
    lines: lines,
    closingBalance: running,
    totalDebits: debits,
    totalCredits: credits,
  );
}

String _q(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// 256-bit cryptographically secure token, URL-safe, no padding.
String generateShareToken([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// Same transform the database applies: hex(sha256(utf8(token))).
String tokenHash(String token) => sha256.convert(utf8.encode(token)).toString();

String statementUrl(String token) => '${Config.statementBaseUrl}#s=$token';
