import 'dart:convert';

import '../core/errors.dart';
import '../domain/models.dart';
import 'ports.dart';

final class FlushResult {
  FlushResult({
    this.synced = 0,
    this.offline = false,
    this.authExpired = false,
    this.rejectedMessage,
  });

  /// Operations confirmed by the server in this run.
  final int synced;

  /// Stopped because there is no connection (operations remain queued).
  final bool offline;
  final bool authExpired;

  /// Set when an operation of the interactive group was refused by the server;
  /// that group was discarded (nothing was saved) and this explains why.
  final String? rejectedMessage;
}

/// Offline-first access: cached reads + outbox (queue, retry, idempotent replay).
final class LedgerRepository {
  LedgerRepository(this.local, this.remote);
  final LocalPort local;
  final RemotePort remote;
  Future<FlushResult>? _inFlight;

  String _cacheKey(String owner) => 'snapshot:$owner';

  Future<Snapshot?> loadCached(String owner) async {
    final text = await local.readCache(_cacheKey(owner));
    if (text == null) return null;
    try {
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      final raw = <String, List<Map<String, dynamic>>>{
        for (final e in (decoded['tables'] as Map<String, dynamic>).entries)
          e.key: List<Map<String, dynamic>>.from(
            (e.value as List).map((x) => Map<String, dynamic>.from(x as Map)),
          ),
      };
      return Snapshot.fromRaw(
        raw,
        syncedAt: DateTime.tryParse((decoded['at'] ?? '') as String),
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Pulls fresh data and refreshes the cache. Throws on network/server failure.
  Future<Snapshot> refresh(String owner) async {
    final raw = await remote.pullAll(owner);
    final now = DateTime.now();
    await local.writeCache(
      _cacheKey(owner),
      jsonEncode({'at': now.toIso8601String(), 'tables': raw}),
    );
    return Snapshot.fromRaw(raw, syncedAt: now);
  }

  Future<void> enqueue(List<OutboxEntry> entries) => local.enqueueAll(entries);

  Future<List<OutboxEntry>> outbox(String owner) => local.entries(owner);

  /// Sends queued operations in order. A permanent failure marks the operation
  /// `failed` and its later group members `blocked` (they depend on it).
  /// When [interactiveGroup] is given and fails permanently, the whole group is
  /// discarded and [FlushResult.rejectedMessage] is returned.
  Future<FlushResult> flush(String owner, {String? interactiveGroup}) async {
    // Never run two flushes at once (double-send risk), but never drop a request
    // either: a caller that arrives mid-flush waits, then flushes what it queued.
    while (_inFlight != null) {
      try {
        await _inFlight;
      } catch (_) {
        /* the other caller handles its own error */
      }
    }
    final run = _flushOnce(owner, interactiveGroup);
    _inFlight = run;
    try {
      return await run;
    } finally {
      _inFlight = null;
    }
  }

  Future<FlushResult> _flushOnce(String owner, String? interactiveGroup) async {
    var synced = 0;
    final all = await local.entries(owner);
    final deadGroups = <String>{};
    // Groups where at least one operation is already confirmed by the server.
    // Such a group can never be "discarded as unsaved": part of it IS saved.
    final partiallySent = <String>{};
    for (final entry in all) {
      if (entry.status != OutboxStatus.pending) {
        deadGroups.add(entry.groupId);
        continue;
      }
      if (deadGroups.contains(entry.groupId)) {
        await local.update(
          entry.copyWith(
            status: OutboxStatus.blocked,
            lastError: 'تعتمد على عملية فاشلة سابقة.',
          ),
        );
        continue;
      }
      try {
        await remote.execute(entry.op, entry.payload);
        await local.remove([entry.id]);
        partiallySent.add(entry.groupId);
        synced++;
      } catch (e) {
        if (isNetworkError(e))
          return FlushResult(synced: synced, offline: true);
        if (isAuthError(e))
          return FlushResult(synced: synced, authExpired: true);
        final message = describeError(e);
        if (interactiveGroup != null &&
            entry.groupId == interactiveGroup &&
            !partiallySent.contains(entry.groupId)) {
          // Nothing of this group reached the server: safe to discard entirely.
          final ids = all
              .where((x) => x.groupId == interactiveGroup)
              .map((x) => x.id)
              .toList();
          await local.remove(ids);
          return FlushResult(synced: synced, rejectedMessage: message);
        }
        // Otherwise keep it visible as failed (a retry or manual review is needed).
        await local.update(
          entry.copyWith(
            status: OutboxStatus.failed,
            attempts: entry.attempts + 1,
            lastError: message,
          ),
        );
        deadGroups.add(entry.groupId);
      }
    }
    return FlushResult(synced: synced);
  }

  /// Puts a failed entry (and blocked members of its group) back in the queue.
  Future<void> retry(String owner, String id) async {
    final all = await local.entries(owner);
    final target = all.where((e) => e.id == id).toList();
    if (target.isEmpty) return;
    final group = target.first.groupId;
    for (final e in all.where(
      (e) => e.groupId == group && e.status != OutboxStatus.pending,
    )) {
      await local.update(
        e.copyWith(status: OutboxStatus.pending, clearError: true),
      );
    }
  }

  /// Discards a group that never reached the server (user-confirmed).
  Future<void> discardGroup(String owner, String groupId) async {
    final all = await local.entries(owner);
    await local.remove(
      all.where((e) => e.groupId == groupId).map((e) => e.id).toList(),
    );
  }
}
