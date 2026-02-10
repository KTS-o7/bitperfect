import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/core/constants/quality_tiers.dart';
import 'package:bitperfect/core/theme/app_theme.dart';
import 'package:bitperfect/core/router/app_router.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/main.dart';

/// Riverpod provider that holds the current [ThemeMode].
///
/// Defaults to [ThemeMode.dark] -- BitPerfect is a dark-first music app.
/// Consumers can update this from the settings page:
///
/// ```dart
/// ref.read(themeModeProvider.notifier).state = ThemeMode.light;
/// ```
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.dark);

/// Root widget of the BitPerfect application.
///
/// Uses [MaterialApp.router] with GoRouter and Riverpod for reactive theme
/// switching. Persists theme changes via [PreferencesService].
class BitPerfectApp extends ConsumerWidget {
  const BitPerfectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoRouter router = ref.watch(appRouterProvider);
    final ThemeMode themeMode = ref.watch(themeModeProvider);

    // Persist theme changes.
    ref.listen<ThemeMode>(themeModeProvider, (_, next) {
      ref.read(preferencesServiceProvider).setThemeMode(next);
    });

    // Persist quality changes.
    ref.listen<QualityTier>(qualityPreferenceProvider, (_, next) {
      ref.read(preferencesServiceProvider).setQuality(next);
    });

    return MaterialApp.router(
      // -- Metadata -----------------------------------------------------------
      title: 'BitPerfect',
      debugShowCheckedModeBanner: false,

      // -- Theme --------------------------------------------------------------
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,

      // -- Router -------------------------------------------------------------
      routerConfig: router,
    );
  }
}
