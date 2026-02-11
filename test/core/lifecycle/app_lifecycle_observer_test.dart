import 'package:flutter_test/flutter_test.dart';
import 'package:bitperfect/core/lifecycle/app_lifecycle_observer.dart';

void main() {
  group('AppLifecycleObserver', () {
    test('can be instantiated', () {
      final observer = AppLifecycleObserver(
        onPaused: () {},
        onResumed: () {},
        onDetached: () {},
      );
      expect(observer, isNotNull);
    });

    test('can be instantiated with null callbacks', () {
      final observer = AppLifecycleObserver();
      expect(observer, isNotNull);
    });
  });
}
