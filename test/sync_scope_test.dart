import 'package:dukkanati/data/sync_scope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('direct outbox writes map only to their changed snapshot tables', () {
    expect(tablesForSyncOperation('update_customer'), {'customers'});
    expect(tablesForSyncOperation('insert_transaction'), {'transactions'});
    expect(tablesForSyncOperation('update_product'), {'products'});
    expect(tablesForSyncOperation('upsert_expense'), {'expenses'});
    expect(tablesForSyncOperation('void_transfer'), {'transfers'});
  });

  test('RPC operations with uncertain side effects require full refresh', () {
    expect(tablesForSyncOperation('create_customer_sale'), isNull);
    expect(tablesForSyncOperation('create_customer_debt'), isNull);
    expect(tablesForSyncOperation('record_stock_purchase'), isNull);
    expect(tablesForSyncOperation('unknown'), isNull);
  });
}
