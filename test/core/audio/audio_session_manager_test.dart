// test/core/audio/audio_session_manager_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:bitperfect/core/audio/audio_session_manager.dart';

void main() {
  group('AudioSessionManager', () {
    test('can be instantiated', () {
      final manager = AudioSessionManager();
      expect(manager, isNotNull);
    });

    test('provides interruption stream', () {
      final manager = AudioSessionManager();
      expect(manager.interruptionStream, isNotNull);
    });

    test('provides becoming noisy stream for headphone disconnect', () {
      final manager = AudioSessionManager();
      expect(manager.becomingNoisyStream, isNotNull);
    });

    test('isConfigured is false before configure()', () {
      final manager = AudioSessionManager();
      expect(manager.isConfigured, isFalse);
    });
  });
}
