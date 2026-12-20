import 'package:dukkanati/domain/calculations.dart';
import 'package:dukkanati/domain/reports.dart';
import 'package:dukkanati/features/auth/login_screen.dart';
import 'package:dukkanati/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  test('every report kind builds without throwing on an empty snapshot', () {
    final s = snapshotOf();
    for (final k in ReportKind.values) {
      final r = buildReport(k, s, Period.all());
      expect(r.title, isNotEmpty);
      for (final row in r.rows) {
        expect(row.length, r.headers.length);
      }
    }
  });

  test('sales report lists non-voided debt entries only', () {
    final s = snapshotOf(
      customers: [
        {'id': 'c1', 'name': 'سلمى', 'opening_balance': 0, 'deleted': false},
      ],
      transactions: [
        {
          'id': 'a',
          'customer_id': 'c1',
          'type': 'debt',
          'amount': 10,
          'occurred_at': '2026-01-10T10:00:00Z',
          'voided': false,
        },
        {
          'id': 'b',
          'customer_id': 'c1',
          'type': 'debt',
          'amount': 20,
          'occurred_at': '2026-01-11T10:00:00Z',
          'voided': true,
        },
        {
          'id': 'c',
          'customer_id': 'c1',
          'type': 'payment',
          'amount': 5,
          'occurred_at': '2026-01-12T10:00:00Z',
          'voided': false,
        },
      ],
    );
    final r = buildReport(ReportKind.sales, s, Period.all());
    expect(r.rows.length, 1);
  });

  group('LoginScreen', () {
    Widget host(Future<String?> Function(String, String) onSignIn) =>
        MaterialApp(
          locale: const Locale('ar'),
          theme: buildTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: LoginScreen(onSignIn: onSignIn, onReset: (_) async => null),
          ),
        );

    testWidgets('validates empty fields without calling sign-in', (
      tester,
    ) async {
      var called = 0;
      await tester.pumpWidget(
        host((e, p) async {
          called++;
          return null;
        }),
      );
      await tester.tap(find.text('تسجيل الدخول'));
      await tester.pump();
      expect(find.text('أدخل بريدًا إلكترونيًا صحيحًا'), findsOneWidget);
      expect(find.text('أدخل كلمة المرور'), findsOneWidget);
      expect(called, 0);
    });

    testWidgets('shows the error returned by sign-in', (tester) async {
      await tester.pumpWidget(
        host((e, p) async => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'),
      );
      await tester.enterText(find.byKey(const Key('email')), 'a@b.com');
      await tester.enterText(find.byKey(const Key('password')), 'secret');
      await tester.tap(find.text('تسجيل الدخول'));
      await tester.pumpAndSettle();
      expect(
        find.text('البريد الإلكتروني أو كلمة المرور غير صحيحة.'),
        findsOneWidget,
      );
    });
  });
}
