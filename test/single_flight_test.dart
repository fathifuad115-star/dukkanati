import 'dart:async';

import 'package:dukkanati/core/single_flight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('concurrent sync callers share work and never overlap passes', () async {
    final flight = SingleFlight<void>();
    final firstPass = Completer<void>();
    var active = 0;
    var maxActive = 0;
    var passes = 0;

    Future<void> syncPass() async {
      active++;
      if (active > maxActive) maxActive = active;
      passes++;
      if (passes == 1) await firstPass.future;
      active--;
    }

    final first = flight.run(syncPass);
    final second = flight.run(syncPass);
    expect(identical(first, second), isTrue);

    firstPass.complete();
    await Future.wait([first, second]);

    expect(passes, 2); // The request during the first pass is preserved.
    expect(maxActive, 1);
  });

  test('multiple refresh triggers are drained without overlapping', () async {
    final flight = SingleFlight<int>();
    final firstRefresh = Completer<void>();
    var active = 0;
    var maxActive = 0;
    var refreshes = 0;

    Future<int> refresh() async {
      active++;
      if (active > maxActive) maxActive = active;
      refreshes++;
      if (refreshes == 1) await firstRefresh.future;
      active--;
      return refreshes;
    }

    final calls = [
      flight.run(refresh),
      flight.run(refresh),
      flight.run(refresh),
    ];
    firstRefresh.complete();
    final results = await Future.wait(calls);

    expect(refreshes, 2); // Several triggers coalesce into one follow-up.
    expect(maxActive, 1);
    expect(results, everyElement(2));
  });

  test('a failed pass can be retried successfully', () async {
    final flight = SingleFlight<int>();
    var attempts = 0;

    Future<int> action() async {
      attempts++;
      if (attempts == 1) throw StateError('temporary failure');
      return 7;
    }

    await expectLater(flight.run(action), throwsA(isA<StateError>()));
    expect(await flight.run(action), 7);
    expect(attempts, 2);
  });

  test(
    'save refresh request during sync refresh causes a trailing refresh',
    () async {
      final refreshFlight = SingleFlight<void>();
      final currentRefresh = Completer<void>();
      var refreshes = 0;

      Future<void> refresh() async {
        refreshes++;
        if (refreshes == 1) await currentRefresh.future;
      }

      final syncRefresh = refreshFlight.run(refresh);
      // This represents _submit requesting its post-save refresh while sync is
      // still refreshing; it must not accept the pre-save snapshot as final.
      final saveRefresh = refreshFlight.run(refresh);
      currentRefresh.complete();
      await Future.wait([syncRefresh, saveRefresh]);

      expect(refreshes, 2);
    },
  );
}
