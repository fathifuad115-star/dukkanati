import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/models.dart';
import 'ports.dart';

/// Every operation maps to a table/RPC that exists in the legacy SQL files.
/// RPC parameter names are copied from those files; nothing is invented.
final class SupabaseGateway implements RemotePort {
  SupabaseGateway(this.client);
  final SupabaseClient client;

  @override
  Future<RawTables> pullAll(String owner) async {
    return pullTables(owner, kTables.toSet());
  }

  @override
  Future<RawTables> pullTables(String owner, Set<String> tables) async {
    if (!kTables.toSet().containsAll(tables)) {
      throw ArgumentError('Unknown snapshot table requested');
    }
    return {for (final table in tables) table: await _pullTable(table, owner)};
  }

  Future<List<Map<String, dynamic>>> _pullTable(
    String table,
    String owner,
  ) async {
    final rows = <Map<String, dynamic>>[];
    var orderBy = table == 'store_settings' ? 'owner' : 'id';
    for (var offset = 0; ; offset += 1000) {
      List<dynamic> page;
      try {
        page = await _page(table, owner, orderBy, offset);
      } on PostgrestException catch (e) {
        // sale_items has no guaranteed id column in the legacy schema.
        if (e.code == '42703' && orderBy == 'id' && table == 'sale_items') {
          orderBy = 'transaction_id';
          page = await _page(table, owner, orderBy, offset);
        } else {
          rethrow;
        }
      }
      rows.addAll(List<Map<String, dynamic>>.from(page));
      if (page.length < 1000) break;
    }
    return rows;
  }

  Future<List<dynamic>> _page(
    String table,
    String owner,
    String orderBy,
    int offset,
  ) => client
      .from(table)
      .select()
      .eq('owner', owner)
      .order(orderBy)
      .range(offset, offset + 999);

  @override
  Future<void> execute(String op, Map<String, dynamic> payload) async {
    switch (op) {
      case 'insert_customer':
        await client
            .from('customers')
            .upsert(payload, onConflict: 'id', ignoreDuplicates: true);
      case 'update_customer':
        await _update('customers', payload);
      case 'set_share_token':
        // payload: {id, share_token, token_hash} (both null = revoke)
        await _mustMatch(
          client
              .from('customers')
              .update({
                'share_token': payload['share_token'],
                'token_hash': payload['token_hash'],
              })
              .eq('id', payload['id'] as String)
              .select('id'),
        );
      case 'insert_transaction':
        // Idempotent: a retry with the same id is ignored by the database.
        await client
            .from('transactions')
            .upsert(payload, onConflict: 'id', ignoreDuplicates: true);
      case 'void_transaction':
        await _mustMatch(
          client
              .from('transactions')
              .update({'voided': true, 'void_reason': payload['void_reason']})
              .eq('id', payload['id'] as String)
              .select('id'),
        );
      case 'insert_product':
        await client
            .from('products')
            .upsert(payload, onConflict: 'id', ignoreDuplicates: true);
      case 'update_product':
        // Partial update: never touches qty_on_hand (stock changes only via RPC).
        await _update('products', payload);
      case 'upsert_expense':
        await client.from('expenses').upsert(payload);
      case 'insert_transfer':
        await client
            .from('transfers')
            .upsert(payload, onConflict: 'id', ignoreDuplicates: true);
      case 'void_transfer':
        await _mustMatch(
          client
              .from('transfers')
              .update({'voided': true, 'void_reason': payload['void_reason']})
              .eq('id', payload['id'] as String)
              .select('id'),
        );
      case 'upsert_settings':
        await client.from('store_settings').upsert(payload);
      case 'record_stock_purchase':
        await _rpcOnce('record_stock_purchase', payload);
      case 'create_customer_sale':
        await _rpcOnce('create_customer_sale', payload);
      case 'create_customer_debt':
        await _rpcOnce('create_customer_debt', payload);
      default:
        throw StateError('Unsupported queued operation: $op');
    }
  }

  /// RPCs carry a client-generated id (p_transaction_id / p_movement_id). If the app
  /// was killed after the server committed but before the local queue entry was
  /// deleted, the replay may hit the operation id primary key (SQLSTATE 23505).
  /// Only that exact id collision is treated as already applied. Other unique
  /// violations must remain failures so the outbox does not lose the operation.
  /// (Whether the RPCs also short-circuit on a repeated id is UNVERIFIED: the
  /// legacy SQL is not part of this repository. See DATABASE_COMPATIBILITY.md.)
  Future<void> _rpcOnce(String fn, Map<String, dynamic> params) async {
    try {
      await client.rpc(fn, params: params);
    } on PostgrestException catch (e) {
      final expectedId = params['p_transaction_id'] ?? params['p_movement_id'];
      if (isRpcReplayOfOperationId(e, expectedId)) return;
      rethrow;
    }
  }

  Future<void> _update(String table, Map<String, dynamic> payload) async {
    final fields = Map<String, dynamic>.from(payload)..remove('id');
    await _mustMatch(
      client
          .from(table)
          .update(fields)
          .eq('id', payload['id'] as String)
          .select('id'),
    );
  }

  /// A PostgREST update that matches no visible row (wrong id, or RLS hides it)
  /// returns success with an empty list. Without this check a void/update would be
  /// dropped from the queue as "synced" although nothing changed.
  Future<void> _mustMatch(Future<List<dynamic>> request) async {
    final rows = await request;
    if (rows.isEmpty) throw StateError('Row not found or not permitted');
  }

  /// Online-only. Same bucket/path convention as legacy (`shop-assets/<owner>/<id>.<ext>`).
  Future<String> uploadImage({
    required String owner,
    required String id,
    required File file,
  }) async {
    final ext = file.path.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final path = '$owner/$id.$ext';
    await client.storage
        .from('shop-assets')
        .upload(
          path,
          file,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return client.storage.from('shop-assets').getPublicUrl(path);
  }
}

/// A unique violation is idempotent only when PostgreSQL reports that the
/// exact operation id already exists. Do not treat unrelated unique
/// constraints (for example, a different business key) as successful replays.
bool isRpcReplayOfOperationId(PostgrestException error, Object? expectedId) {
  if (error.code != '23505' || expectedId is! String || expectedId.isEmpty) {
    return false;
  }
  final details = error.details;
  return details is String &&
      details.trim() == 'Key (id)=($expectedId) already exists.';
}
