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
  String _deltaCacheKey(String owner) => 'snapshot-delta:$owner';

  Future<Snapshot?> loadCached(String owner) async {
    final cached = await _readCachedRaw(owner);
    if (cached == null) return null;
    return Snapshot.fromRaw(cached.tables, syncedAt: cached.syncedAt);
  }

  Future<({RawTables tables, DateTime? syncedAt, String? baseAt})?>
  _readCachedRaw(
    String owner,
  ) async {
    final text = await local.readCache(_cacheKey(owner));
    if (text == null) return null;
    try {
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      final baseAt = DateTime.tryParse((decoded['at'] ?? '') as String);
      final raw = _decodeTables(decoded['tables']);
      var latestAt = baseAt;
      final deltaText = await local.readCache(_deltaCacheKey(owner));
      if (deltaText != null) {
        try {
          final delta = jsonDecode(deltaText) as Map<String, dynamic>;
          if (delta['base_at'] != decoded['at']) {
            return (
              tables: raw,
              syncedAt: latestAt,
              baseAt: decoded['at'] as String?,
            );
          }
          final deltaTables = Map<String, dynamic>.from(delta['tables'] as Map);
          for (final entry in deltaTables.entries) {
            if (!kTables.contains(entry.key)) continue;
            final value = Map<String, dynamic>.from(entry.value as Map);
            final at = DateTime.tryParse((value['at'] ?? '') as String);
            if (at == null || (baseAt != null && !at.isAfter(baseAt))) continue;
            raw[entry.key] = _decodeRows(value['rows']);
            if (latestAt == null || at.isAfter(latestAt)) latestAt = at;
          }
        } on FormatException {
          // A broken partial-cache record must not hide a valid base snapshot.
        } on TypeError {
          // Keep the valid base and let the next sync replace this delta.
        }
      }
      return (
        tables: raw,
        syncedAt: latestAt,
        baseAt: decoded['at'] as String?,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  RawTables _decodeTables(Object? value) {
    final tables = Map<String, dynamic>.from(value as Map);
    return {
      for (final entry in tables.entries) entry.key: _decodeRows(entry.value),
    };
  }

  List<Map<String, dynamic>> _decodeRows(Object? value) =>
      List<Map<String, dynamic>>.from(
        (value as List).map((row) => Map<String, dynamic>.from(row as Map)),
      );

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

  /// Refreshes only server-confirmed tables. A valid base cache is required;
  /// otherwise a full refresh establishes a complete trusted snapshot.
  Future<Snapshot> refreshTables(String owner, Set<String> tables) async {
    if (tables.isEmpty) {
      final cached = await loadCached(owner);
      return cached ?? refresh(owner);
    }
    if (!kTables.toSet().containsAll(tables)) {
      throw ArgumentError('Unknown snapshot table requested');
    }
    final cached = await _readCachedRaw(owner);
    if (cached == null || cached.baseAt == null || cached.syncedAt == null) {
      return refresh(owner);
    }

    final updates = await remote.pullTables(owner, tables);
    if (!tables.toSet().containsAll(updates.keys)) {
      throw StateError('Remote returned an unrequested table');
    }
    final now = DateTime.now();
    final deltas = <String, dynamic>{};
    final deltaText = await local.readCache(_deltaCacheKey(owner));
    if (deltaText != null) {
      try {
        final oldDelta = jsonDecode(deltaText) as Map<String, dynamic>;
        if (oldDelta['base_at'] == cached.baseAt) {
          deltas.addAll(
            Map<String, dynamic>.from(oldDelta['tables'] as Map),
          );
        }
      } on FormatException {
        // Rebuild the small overlay from the confirmed tables below.
      } on TypeError {
        // Rebuild the small overlay from the confirmed tables below.
      }
    }
    for (final table in tables) {
      final rows = updates[table];
      if (rows == null) throw StateError('Remote omitted a requested table');
      cached.tables[table] = rows;
      deltas[table] = {'at': now.toIso8601String(), 'rows': rows};
    }
    await local.writeCache(
      _deltaCacheKey(owner),
      jsonEncode({
        'base_at': cached.baseAt,
        'tables': deltas,
      }),
    );
    return Snapshot.fromRaw(cached.tables, syncedAt: now);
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
