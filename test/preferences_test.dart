import 'package:dukkanati/application/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
