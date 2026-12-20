import 'package:dukkanati/features/auth/initial_data_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('startup without a trusted snapshot shows no financial values', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: InitialDataScreen(
          loading: true,
          offline: false,
          error: null,
          onRetry: () async {},
        ),
      ),
    );

    expect(find.text('جارٍ تحميل بيانات المتجر…'), findsOneWidget);
    expect(find.text('0.00'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('offline startup offers a retry without showing dashboard data', (
    tester,
  ) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: InitialDataScreen(
          loading: false,
          offline: true,
          error: null,
          onRetry: () async {
            retried = true;
          },
        ),
      ),
    );

    expect(find.textContaining('تعذّر تحميل بيانات المتجر'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    expect(retried, isTrue);
    expect(find.text('0.00'), findsNothing);
  });
}
