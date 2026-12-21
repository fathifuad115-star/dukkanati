import 'package:dukkanati/application/app_controller.dart';
import 'package:dukkanati/data/remote_gateway.dart';
import 'package:dukkanati/data/repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fakes.dart';

void main() {
  test('personalization cache keys are isolated by account', () {
    expect(userPreferenceCacheKey('user-a', 'theme'), 'pref:user-a:theme');
    expect(userPreferenceCacheKey('user-b', 'theme'), 'pref:user-b:theme');
    expect(
      userPreferenceCacheKey('user-a', 'background'),
      'pref:user-a:background',
    );
    expect(
      userPreferenceCacheKey('guest', 'theme'),
      isNot(userPreferenceCacheKey('user-a', 'theme')),
    );
  });

  test('startup does not apply a legacy global theme preference', () async {
    final local = InMemoryLocal();
    await local.writeCache('pref:theme', ThemeMode.dark.name);
    final client = SupabaseClient('https://example.supabase.co', 'test-key');
    final controller = AppController(
      client: client,
      repo: LedgerRepository(local, FakeRemote()),
      gateway: SupabaseGateway(client),
    );
    addTearDown(controller.dispose);

    await controller.init();

    expect(controller.themeMode, ThemeMode.system);
  });
}
