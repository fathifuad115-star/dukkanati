/// Returns snapshot tables whose persisted rows are directly changed by [op].
/// Null means the operation is an RPC with side effects that are not fully
/// represented by its controller payload, so callers must use a full refresh.
Set<String>? tablesForSyncOperation(String op) => switch (op) {
  'insert_customer' || 'update_customer' || 'set_share_token' => {'customers'},
  'insert_transaction' || 'void_transaction' => {'transactions'},
  'insert_product' || 'update_product' => {'products'},
  'upsert_expense' => {'expenses'},
  'insert_transfer' || 'void_transfer' => {'transfers'},
  'upsert_settings' => {'store_settings'},
  _ => null,
};
