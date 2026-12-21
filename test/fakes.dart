import 'package:dukkanati/data/ports.dart';
import 'package:dukkanati/domain/models.dart';

class InMemoryLocal implements LocalPort {
  final List<OutboxEntry> _entries = [];
  final Map<String, String> _cache = {};
  int _seq = 0;
  Object? enqueueFailure;

  @override
  Future<void> enqueueAll(List<OutboxEntry> entries) async {
    if (enqueueFailure case final error?) throw error;
    for (final e in entries) {
      if (_entries.any((x) => x.id == e.id)) continue;
      _entries.add(
        OutboxEntry(
          id: e.id,
          owner: e.owner,
          groupId: e.groupId,
          op: e.op,
          payload: e.payload,
          label: e.label,
          status: e.status,
          seq: ++_seq,
        ),
      );
    }
  }

  @override
  Future<List<OutboxEntry>> entries(String owner) async =>
      _entries.where((e) => e.owner == owner).toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));

  @override
  Future<void> update(OutboxEntry entry) async {
    final i = _entries.indexWhere((x) => x.id == entry.id);
    if (i >= 0) _entries[i] = entry;
  }

  @override
  Future<void> remove(List<String> ids) async =>
      _entries.removeWhere((e) => ids.contains(e.id));

  @override
  Future<String?> readCache(String key) async => _cache[key];

  @override
  Future<void> writeCache(String key, String json) async => _cache[key] = json;
}

class FakeRemote implements RemotePort {
  final List<String> executed = [];
  final List<Set<String>> tablePulls = [];
  int fullPulls = 0;
  Object? Function(String op, Map<String, dynamic> payload)? failWith;
  Object? pullFailure;
  RawTables tables = {};

  @override
  Future<void> execute(String op, Map<String, dynamic> payload) async {
    final error = failWith?.call(op, payload);
    if (error != null) throw error;
    executed.add(op);
  }

  @override
  Future<RawTables> pullAll(String owner) async {
    fullPulls++;
    if (pullFailure case final error?) throw error;
    return tables;
  }

  @override
  Future<RawTables> pullTables(String owner, Set<String> requested) async {
    tablePulls.add(Set<String>.of(requested));
    if (pullFailure case final error?) throw error;
    return {for (final table in requested) table: tables[table] ?? []};
  }
}

OutboxEntry entry(String id, String group, String op, {String owner = 'u1'}) =>
    OutboxEntry(
      id: id,
      owner: owner,
      groupId: group,
      op: op,
      payload: {'id': id},
      label: op,
    );

Snapshot snapshotOf({
  List<Map<String, dynamic>> customers = const [],
  List<Map<String, dynamic>> transactions = const [],
  List<Map<String, dynamic>> products = const [],
  List<Map<String, dynamic>> movements = const [],
  List<Map<String, dynamic>> saleItems = const [],
  List<Map<String, dynamic>> expenses = const [],
  List<Map<String, dynamic>> transfers = const [],
}) => Snapshot.fromRaw({
  'customers': customers,
  'transactions': transactions,
  'products': products,
  'inventory_movements': movements,
  'sale_items': saleItems,
  'expenses': expenses,
  'transfers': transfers,
});
