import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'ports.dart';

/// SQLite-backed outbox and read cache (Android).
final class LocalStore implements LocalPort {
  Database? _db;

  Future<Database> get _database async {
    final existing = _db;
    if (existing != null) return existing;
    final path = p.join(await getDatabasesPath(), 'dukkanati.db');
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE outbox (
            seq INTEGER PRIMARY KEY AUTOINCREMENT,
            id TEXT NOT NULL UNIQUE,
            owner TEXT NOT NULL,
            group_id TEXT NOT NULL,
            op TEXT NOT NULL,
            payload TEXT NOT NULL,
            label TEXT NOT NULL,
            status TEXT NOT NULL,
            attempts INTEGER NOT NULL DEFAULT 0,
            last_error TEXT
          )''');
        await db.execute(
          'CREATE TABLE cache (key TEXT PRIMARY KEY, json TEXT NOT NULL)',
        );
      },
    );
    _db = db;
    return db;
  }

  @override
  Future<void> enqueueAll(List<OutboxEntry> entries) async {
    final db = await _database;
    final batch = db.batch();
    for (final e in entries) {
      batch.insert('outbox', {
        'id': e.id,
        'owner': e.owner,
        'group_id': e.groupId,
        'op': e.op,
        'payload': jsonEncode(e.payload),
        'label': e.label,
        'status': e.status.name,
        'attempts': e.attempts,
        'last_error': e.lastError,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<OutboxEntry>> entries(String owner) async {
    final db = await _database;
    final rows = await db.query(
      'outbox',
      where: 'owner = ?',
      whereArgs: [owner],
      orderBy: 'seq ASC',
    );
    return rows
        .map(
          (r) => OutboxEntry(
            id: r['id'] as String,
            owner: r['owner'] as String,
            groupId: r['group_id'] as String,
            op: r['op'] as String,
            payload: Map<String, dynamic>.from(
              jsonDecode(r['payload'] as String) as Map,
            ),
            label: r['label'] as String,
            status: OutboxStatus.values.byName(r['status'] as String),
            attempts: r['attempts'] as int,
            lastError: r['last_error'] as String?,
            seq: r['seq'] as int,
          ),
        )
        .toList();
  }

  @override
  Future<void> update(OutboxEntry e) async {
    final db = await _database;
    await db.update(
      'outbox',
      {
        'status': e.status.name,
        'attempts': e.attempts,
        'last_error': e.lastError,
      },
      where: 'id = ?',
      whereArgs: [e.id],
    );
  }

  @override
  Future<void> remove(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await _database;
    final batch = db.batch();
    for (final id in ids) {
      batch.delete('outbox', where: 'id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<String?> readCache(String key) async {
    final db = await _database;
    final rows = await db.query(
      'cache',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['json'] as String;
  }

  @override
  Future<void> writeCache(String key, String json) async {
    final db = await _database;
    await db.insert('cache', {
      'key': key,
      'json': json,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
