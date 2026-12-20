import 'package:dukkanati/data/ports.dart';
import 'package:dukkanati/data/repository.dart';
import 'package:dukkanati/domain/calculations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late InMemoryLocal local;
  late FakeRemote remote;
  late LedgerRepository repo;

  setUp(() {
    local = InMemoryLocal();
    remote = FakeRemote();
    repo = LedgerRepository(local, remote);
  });

  test('successful flush sends in order and empties the outbox', () async {
    await repo.enqueue([
      entry('1', 'g1', 'create_customer_sale'),
      entry('2', 'g1', 'insert_transaction'),
    ]);
    final res = await repo.flush('u1');
    expect(res.synced, 2);
    expect(remote.executed, ['create_customer_sale', 'insert_transaction']);
    expect(await repo.outbox('u1'), isEmpty);
  });

  test(
    'enqueue durably queues operations without waiting for remote writes',
    () async {
      final local = InMemoryLocal();
      final remote = FakeRemote();
      final repo = LedgerRepository(local, remote);

      await repo.enqueue([
        entry('save-1', 'group-1', 'insert_customer'),
        entry('save-2', 'group-1', 'insert_transaction'),
      ]);

      expect(remote.executed, isEmpty);
      expect((await repo.outbox('u1')).map((e) => e.id), ['save-1', 'save-2']);
    },
  );

  test(
    'enqueue failure is propagated and nothing is reported as queued',
    () async {
      local.enqueueFailure = StateError('local write failed');

      await expectLater(
        repo.enqueue([entry('not-saved', 'group', 'insert_customer')]),
        throwsA(isA<StateError>()),
      );
      expect(await repo.outbox('u1'), isEmpty);
      expect(remote.executed, isEmpty);
    },
  );

  test(
    'network failure keeps operations pending (never marks them synced)',
    () async {
      remote.failWith = (_, __) =>
          Exception('SocketException: Failed host lookup');
      await repo.enqueue([entry('1', 'g1', 'create_customer_sale')]);
      final res = await repo.flush('u1');
      expect(res.offline, isTrue);
      final left = await repo.outbox('u1');
      expect(left.single.status, OutboxStatus.pending);
    },
  );

  test(
    'permanent failure marks failed and blocks the same group, other groups continue',
    () async {
      remote.failWith = (op, p) =>
          p['id'] == '1' ? Exception('Insufficient stock for Milk') : null;
      await repo.enqueue([
        entry('1', 'g1', 'create_customer_sale'),
        entry('2', 'g1', 'insert_transaction'),
        entry('3', 'g2', 'insert_transaction'),
      ]);
      final res = await repo.flush('u1');
      expect(res.synced, 1);
      final left = await repo.outbox('u1');
      expect(left.map((e) => e.id), ['1', '2']);
      expect(left[0].status, OutboxStatus.failed);
      expect(left[0].lastError, contains('Milk'));
      expect(left[1].status, OutboxStatus.blocked);
      expect(remote.executed, ['insert_transaction']); // only g2's op was sent
    },
  );

  test(
    'interactive group rejected by server is discarded and reported',
    () async {
      remote.failWith = (_, __) => Exception('Insufficient stock for Milk');
      await repo.enqueue([
        entry('1', 'g1', 'create_customer_sale'),
        entry('2', 'g1', 'insert_transaction'),
      ]);
      final res = await repo.flush('u1', interactiveGroup: 'g1');
      expect(res.rejectedMessage, contains('Milk'));
      expect(await repo.outbox('u1'), isEmpty);
    },
  );

  test(
    'retry re-queues failed and blocked members; next flush succeeds',
    () async {
      remote.failWith = (_, p) =>
          p['id'] == '1' ? Exception('Product not found') : null;
      await repo.enqueue([
        entry('1', 'g1', 'create_customer_sale'),
        entry('2', 'g1', 'insert_transaction'),
      ]);
      await repo.flush('u1');
      remote.failWith = null;
      await repo.retry('u1', '1');
      expect(
        (await repo.outbox(
          'u1',
        )).every((e) => e.status == OutboxStatus.pending),
        isTrue,
      );
      final res = await repo.flush('u1');
      expect(res.synced, 2);
      expect(await repo.outbox('u1'), isEmpty);
    },
  );

  test(
    'duplicate enqueue of the same operation id is ignored (idempotency key)',
    () async {
      await repo.enqueue([entry('1', 'g1', 'insert_transaction')]);
      await repo.enqueue([entry('1', 'g1', 'insert_transaction')]);
      expect((await repo.outbox('u1')).length, 1);
    },
  );

  test('outbox is scoped per owner', () async {
    await repo.enqueue([
      entry('1', 'g1', 'insert_transaction', owner: 'u1'),
      entry('2', 'g2', 'insert_transaction', owner: 'u2'),
    ]);
    expect((await repo.outbox('u1')).single.id, '1');
    await repo.flush('u1');
    expect((await repo.outbox('u2')).length, 1);
  });

  test(
    'interactive group already PARTLY sent is kept as failed, never reported as unsaved',
    () async {
      // sale (id 1) reaches the server; the payment (id 2) is then refused.
      remote.failWith = (_, p) =>
          p['id'] == '2' ? Exception('Debt amount must be positive') : null;
      await repo.enqueue([
        entry('1', 'g1', 'create_customer_sale'),
        entry('2', 'g1', 'insert_transaction'),
      ]);
      final res = await repo.flush('u1', interactiveGroup: 'g1');
      expect(res.rejectedMessage, isNull);
      expect(res.synced, 1);
      final left = await repo.outbox('u1');
      expect(left.single.id, '2');
      expect(left.single.status, OutboxStatus.failed);
    },
  );

  test(
    'discarding a partially sent group removes only the unsent remainder',
    () async {
      remote.failWith = (_, p) =>
          p['id'] == '2' ? Exception('Debt amount must be positive') : null;
      await repo.enqueue([
        entry('1', 'g1', 'create_customer_sale'),
        entry('2', 'g1', 'insert_transaction'),
      ]);
      await repo.flush('u1', interactiveGroup: 'g1');

      await repo.discardGroup('u1', 'g1');

      expect(remote.executed, ['create_customer_sale']);
      expect(await repo.outbox('u1'), isEmpty);
    },
  );

  test('concurrent flush calls never send the same operation twice', () async {
    await repo.enqueue([
      entry('1', 'g1', 'insert_transaction'),
      entry('2', 'g2', 'insert_transaction'),
    ]);
    final results = await Future.wait([repo.flush('u1'), repo.flush('u1')]);
    expect(remote.executed.length, 2);
    expect(results.fold<int>(0, (a, r) => a + r.synced), 2);
  });

  test('an operation queued while another flush runs is still sent', () async {
    await repo.enqueue([entry('1', 'g1', 'insert_transaction')]);
    final first = repo.flush('u1');
    await repo.enqueue([entry('2', 'g2', 'insert_transaction')]);
    final second = repo.flush('u1', interactiveGroup: 'g2');
    await Future.wait([first, second]);
    expect(await repo.outbox('u1'), isEmpty);
  });

  test('auth expiry keeps everything queued', () async {
    remote.failWith = (_, __) => Exception('JWT expired');
    await repo.enqueue([entry('1', 'g1', 'create_customer_sale')]);
    final res = await repo.flush('u1');
    expect(res.authExpired, isTrue);
    expect((await repo.outbox('u1')).single.status, OutboxStatus.pending);
  });

  test('refresh caches the snapshot for offline reads', () async {
    remote.tables = {
      'customers': [
        {'id': 'c1', 'name': 'سلمى', 'opening_balance': 5, 'deleted': false},
      ],
    };
    await repo.refresh('u1');
    final cached = await repo.loadCached('u1');
    expect(cached?.customers.single.name, 'سلمى');
    expect(cached?.syncedAt, isNotNull);
    expect(await repo.loadCached('other-user'), isNull);
  });

  test(
    'targeted refresh updates requested cached table and keeps the rest',
    () async {
      remote.tables = {
        'customers': [
          {
            'id': 'c1',
            'name': 'Before',
            'opening_balance': 0,
            'deleted': false,
          },
        ],
        'products': [
          {'id': 'p1', 'name': 'Product', 'sale_price': 4, 'qty_on_hand': 3},
        ],
      };
      await repo.refresh('u1');
      remote.tables['customers'] = [
        {'id': 'c1', 'name': 'After', 'opening_balance': 0, 'deleted': false},
      ];

      final updated = await repo.refreshTables('u1', {'customers'});
      final cached = (await repo.loadCached('u1'))!;

      expect(remote.fullPulls, 1);
      expect(remote.tablePulls, [
        <String>{'customers'},
      ]);
      expect(updated.customers.single.name, 'After');
      expect(cached.customers.single.name, 'After');
      expect(cached.products.single.name, 'Product');
    },
  );

  test(
    'targeted refresh falls back to full pull without a complete cache',
    () async {
      remote.tables = {
        'customers': [
          {
            'id': 'c1',
            'name': 'Customer',
            'opening_balance': 0,
            'deleted': false,
          },
        ],
      };

      final snapshot = await repo.refreshTables('u1', {'customers'});

      expect(remote.fullPulls, 1);
      expect(remote.tablePulls, isEmpty);
      expect(snapshot.customers.single.id, 'c1');
    },
  );

  test(
    'targeted refreshes compose and a full refresh replaces the overlay',
    () async {
      remote.tables = {
        'customers': [
          {
            'id': 'c1',
            'name': 'Customer 1',
            'opening_balance': 0,
            'deleted': false,
          },
        ],
        'products': [
          {'id': 'p1', 'name': 'Product 1', 'sale_price': 4, 'qty_on_hand': 3},
        ],
      };
      await repo.refresh('u1');

      remote.tables['customers'] = [
        {
          'id': 'c1',
          'name': 'Updated customer',
          'opening_balance': 0,
          'deleted': false,
        },
      ];
      await repo.refreshTables('u1', {'customers'});

      remote.tables['products'] = [
        {
          'id': 'p1',
          'name': 'Updated product',
          'sale_price': 4,
          'qty_on_hand': 3,
        },
      ];
      await repo.refreshTables('u1', {'products'});

      final composed = (await repo.loadCached('u1'))!;
      expect(composed.customers.single.name, 'Updated customer');
      expect(composed.products.single.name, 'Updated product');

      remote.tables['customers'] = [
        {
          'id': 'c1',
          'name': 'Full refresh customer',
          'opening_balance': 0,
          'deleted': false,
        },
      ];
      await repo.refresh('u1');

      final replaced = (await repo.loadCached('u1'))!;
      expect(replaced.customers.single.name, 'Full refresh customer');
      expect(replaced.products.single.name, 'Updated product');
    },
  );

  test('a valid empty cache is a trusted empty snapshot', () async {
    await repo.refresh('u1');

    final cached = await repo.loadCached('u1');

    expect(cached, isNotNull);
    expect(cached!.customers, isEmpty);
    expect(cached.products, isEmpty);
    expect(cached.transactions, isEmpty);
  });

  test('corrupt cache is ignored and a later refresh replaces it', () async {
    await local.writeCache('snapshot:u1', '{not valid json');

    expect(await repo.loadCached('u1'), isNull);

    remote.tables = {
      'customers': [
        {
          'id': 'c1',
          'name': 'Customer',
          'opening_balance': 0,
          'deleted': false,
        },
      ],
    };
    await repo.refresh('u1');

    expect((await repo.loadCached('u1'))?.customers.single.id, 'c1');
  });

  test(
    'failed remote refresh leaves pending outbox operations intact',
    () async {
      await repo.enqueue([entry('pending-1', 'g1', 'insert_transaction')]);
      remote.pullFailure = Exception('SocketException: Failed host lookup');

      await expectLater(repo.refresh('u1'), throwsException);

      final pending = await repo.outbox('u1');
      expect(pending.single.id, 'pending-1');
      expect(pending.single.status, OutboxStatus.pending);
    },
  );

  test(
    'cache round-trip preserves calculated metrics for the same data',
    () async {
      remote.tables = {
        'customers': [
          {
            'id': 'c1',
            'name': 'Customer',
            'opening_balance': 10,
            'deleted': false,
          },
        ],
        'transactions': [
          {
            'id': 't1',
            'customer_id': 'c1',
            'type': 'payment',
            'amount': 3,
            'occurred_at': '2026-05-10T10:00:00Z',
            'voided': false,
          },
        ],
      };
      final fresh = await repo.refresh('u1');
      final cached = (await repo.loadCached('u1'))!;
      final period = Period(DateTime(2026, 1, 1), DateTime(2027, 1, 1), 'all');

      expect(
        computeMetrics(cached, period).cashCollected.cents,
        computeMetrics(fresh, period).cashCollected.cents,
      );
      expect(
        computeMetrics(cached, period).receivables.cents,
        computeMetrics(fresh, period).receivables.cents,
      );
    },
  );
}
