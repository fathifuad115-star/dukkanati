import '../domain/models.dart';

enum OutboxStatus { pending, failed, blocked }

/// One queued write. `id` doubles as the idempotency key carried in the payload.
final class OutboxEntry {
  OutboxEntry({
    required this.id,
    required this.owner,
    required this.groupId,
    required this.op,
    required this.payload,
    required this.label,
    this.status = OutboxStatus.pending,
    this.attempts = 0,
    this.lastError,
    this.seq = 0,
  });

  final String id;
  final String owner;
  final String groupId;
  final String op;
  final Map<String, dynamic> payload;
  final String label;
  final OutboxStatus status;
  final int attempts;
  final String? lastError;
  final int seq;

  OutboxEntry copyWith({
    OutboxStatus? status,
    int? attempts,
    String? lastError,
    bool clearError = false,
  }) => OutboxEntry(
    id: id,
    owner: owner,
    groupId: groupId,
    op: op,
    payload: payload,
    label: label,
    status: status ?? this.status,
    attempts: attempts ?? this.attempts,
    lastError: clearError ? null : (lastError ?? this.lastError),
    seq: seq,
  );
}

abstract interface class LocalPort {
  Future<void> enqueueAll(List<OutboxEntry> entries);
  Future<List<OutboxEntry>> entries(String owner);
  Future<void> update(OutboxEntry entry);
  Future<void> remove(List<String> ids);
  Future<String?> readCache(String key);
  Future<void> writeCache(String key, String json);
}

abstract interface class RemotePort {
  Future<RawTables> pullAll(String owner);
  Future<RawTables> pullTables(String owner, Set<String> tables);
  Future<void> execute(String op, Map<String, dynamic> payload);
}
