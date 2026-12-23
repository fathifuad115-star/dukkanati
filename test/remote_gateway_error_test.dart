import 'package:dukkanati/data/remote_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const operationId = '7a0a5870-88f1-4a3f-9c68-32aeb204f3e0';

  test('recognizes a duplicate for the exact operation id', () {
    final error = PostgrestException(
      message: 'duplicate key value violates unique constraint',
      code: '23505',
      details: 'Key (id)=($operationId) already exists.',
    );

    expect(isRpcReplayOfOperationId(error, operationId), isTrue);
  });

  test('does not swallow a different unique constraint violation', () {
    final error = PostgrestException(
      message: 'duplicate key value violates unique constraint',
      code: '23505',
      details: 'Key (token_hash)=(existing-hash) already exists.',
    );

    expect(isRpcReplayOfOperationId(error, operationId), isFalse);
  });

  test('does not recognize a duplicate for a different operation id', () {
    final error = PostgrestException(
      message: 'duplicate key value violates unique constraint',
      code: '23505',
      details: 'Key (id)=($operationId) already exists.',
    );

    expect(isRpcReplayOfOperationId(error, 'another-id'), isFalse);
  });

  test('does not treat another PostgreSQL error as an idempotent replay', () {
    final error = PostgrestException(
      message: 'permission denied',
      code: '42501',
      details: 'Key (id)=($operationId) already exists.',
    );

    expect(isRpcReplayOfOperationId(error, operationId), isFalse);
  });
}
