import '../core/format.dart';
import '../core/money.dart';

String debtReminderMessage({
  required String customerName,
  required Money balance,
  required String storeName,
  String? statementLink,
}) {
  final b = StringBuffer()
    ..writeln('مرحبًا $customerName،')
    ..writeln(
      'تذكير ودّي من $storeName: رصيدك المستحق ${formatMoney(balance)}.',
    );
  if (statementLink != null) {
    b
      ..writeln('كشف حسابك:')
      ..writeln(statementLink);
  }
  b.write('شكرًا لتعاملك معنا.');
  return b.toString();
}

String paymentConfirmationMessage({
  required String customerName,
  required Money paid,
  required Money balance,
  required String storeName,
  String? statementLink,
}) {
  final b = StringBuffer()
    ..writeln('مرحبًا $customerName،')
    ..writeln(
      'استلمنا دفعتك ${formatMoney(paid)}. الرصيد المتبقي ${formatMoney(balance)}.',
    );
  if (statementLink != null) {
    b
      ..writeln('كشف حسابك:')
      ..writeln(statementLink);
  }
  b.write('شكرًا لك — $storeName');
  return b.toString();
}
