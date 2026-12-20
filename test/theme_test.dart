import 'package:dukkanati/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'light and dark themes preserve brand palette and accessible actions',
    () {
      for (final brightness in Brightness.values) {
        final theme = buildTheme(brightness);

        expect(theme.useMaterial3, isTrue);
        expect(theme.colorScheme.tertiary, Brand.gold);
        expect(
          theme.filledButtonTheme.style?.minimumSize?.resolve({}),
          const Size(48, 48),
        );
        expect(
          theme.outlinedButtonTheme.style?.minimumSize?.resolve({}),
          const Size(48, 48),
        );
      }
    },
  );
}
