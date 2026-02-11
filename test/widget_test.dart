import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/player/domain/playback_state.dart';
import 'package:bitperfect/features/library/presentation/history_providers.dart';
import 'package:bitperfect/features/library/data/history_repository.dart';

/// Mock HistoryRepository that doesn't use Hive.
class MockHistoryRepository extends HistoryRepository {
  @override
  Future<void> init() async {
    // No-op - don't initialize Hive
  }

  @override
  Future<List<HistoryEntry>> getAll() async => [];

  @override
  Future<void> record(dynamic track) async {}

  @override
  Future<void> clear() async {}
}

/// Mock HistoryNotifier that returns empty state.
class MockHistoryNotifier extends StateNotifier<List<HistoryEntry>> {
  MockHistoryNotifier() : super([]);

  Future<void> record(dynamic track) async {}
  Future<void> clear() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BitPerfect App', () {
    testWidgets('App can initialize provider scope with mock dependencies', (
      WidgetTester tester,
    ) async {
      // Create mock repository
      final mockHistoryRepo = MockHistoryRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            // Override history repository to avoid Hive initialization
            historyRepositoryProvider.overrideWithValue(mockHistoryRepo),
          ],
          child: MaterialApp(
            home: Scaffold(body: Center(child: Text('BitPerfect Test'))),
          ),
        ),
      );

      // Allow the widget tree to settle
      await tester.pump();

      // Verify the widget tree was created
      expect(find.byType(MaterialApp), findsOneWidget);
      expect(find.text('BitPerfect Test'), findsOneWidget);
    });

    testWidgets('HistoryNotifier can be created with mock repository', (
      WidgetTester tester,
    ) async {
      final mockHistoryRepo = MockHistoryRepository();

      late List<HistoryEntry> capturedHistory;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            historyRepositoryProvider.overrideWithValue(mockHistoryRepo),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              capturedHistory = ref.watch(historyProvider);
              return const SizedBox();
            },
          ),
        ),
      );

      await tester.pump();

      // History should be empty with mock
      expect(capturedHistory, isEmpty);
    });

    testWidgets('PlayerState.initial has correct defaults', (
      WidgetTester tester,
    ) async {
      // Test the PlayerState default values
      const state = PlayerState(status: PlaybackState.idle);

      expect(state.status, PlaybackState.idle);
      expect(state.position, Duration.zero);
      expect(state.duration, Duration.zero);
      expect(state.bufferedPosition, Duration.zero);
      expect(state.currentTrack, isNull);
      expect(state.manifest, isNull);
      expect(state.errorMessage, isNull);
      expect(state.hasTrack, isFalse);
      expect(state.isPlaying, isFalse);
      expect(state.progress, 0.0);
    });
  });
}
