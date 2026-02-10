import 'package:flutter/material.dart';

/// Centralized color definitions for the BitPerfect music streaming app.
///
/// Uses a deep purple / indigo palette with accent colors tailored for
/// playback indicators, waveforms, and audio-quality badges.
abstract final class AppColors {
  // ---------------------------------------------------------------------------
  // Seed / Brand
  // ---------------------------------------------------------------------------

  /// The single seed color from which Material 3 tonal palettes are derived.
  static const Color seed = Color(0xFF5C4DB1);

  // ---------------------------------------------------------------------------
  // Primary palette  (deep purple-indigo)
  // ---------------------------------------------------------------------------

  static const Color primaryDark = Color(0xFFCFBCFF);
  static const Color onPrimaryDark = Color(0xFF351F78);
  static const Color primaryContainerDark = Color(0xFF4C3990);
  static const Color onPrimaryContainerDark = Color(0xFFE9DDFF);

  static const Color primaryLight = Color(0xFF6550A6);
  static const Color onPrimaryLight = Color(0xFFFFFFFF);
  static const Color primaryContainerLight = Color(0xFFE9DDFF);
  static const Color onPrimaryContainerLight = Color(0xFF20095E);

  // ---------------------------------------------------------------------------
  // Secondary palette
  // ---------------------------------------------------------------------------

  static const Color secondaryDark = Color(0xFFCCC2DC);
  static const Color onSecondaryDark = Color(0xFF332D41);
  static const Color secondaryContainerDark = Color(0xFF4A4458);
  static const Color onSecondaryContainerDark = Color(0xFFE8DEF8);

  static const Color secondaryLight = Color(0xFF625B71);
  static const Color onSecondaryLight = Color(0xFFFFFFFF);
  static const Color secondaryContainerLight = Color(0xFFE8DEF8);
  static const Color onSecondaryContainerLight = Color(0xFF1D192B);

  // ---------------------------------------------------------------------------
  // Tertiary palette (warm accent for highlights / badges)
  // ---------------------------------------------------------------------------

  static const Color tertiaryDark = Color(0xFFEFB8C8);
  static const Color onTertiaryDark = Color(0xFF492532);
  static const Color tertiaryContainerDark = Color(0xFF633B48);
  static const Color onTertiaryContainerDark = Color(0xFFFFD8E4);

  static const Color tertiaryLight = Color(0xFF7D5260);
  static const Color onTertiaryLight = Color(0xFFFFFFFF);
  static const Color tertiaryContainerLight = Color(0xFFFFD8E4);
  static const Color onTertiaryContainerLight = Color(0xFF31111D);

  // ---------------------------------------------------------------------------
  // Surface / Background  (dark mode)
  // ---------------------------------------------------------------------------

  static const Color surfaceDark = Color(0xFF1C1B1F);
  static const Color onSurfaceDark = Color(0xFFE6E1E5);
  static const Color surfaceVariantDark = Color(0xFF49454F);
  static const Color onSurfaceVariantDark = Color(0xFFCAC4D0);
  static const Color surfaceContainerLowestDark = Color(0xFF110F13);
  static const Color surfaceContainerLowDark = Color(0xFF1E1C20);
  static const Color surfaceContainerDark = Color(0xFF232127);
  static const Color surfaceContainerHighDark = Color(0xFF2D2B31);
  static const Color surfaceContainerHighestDark = Color(0xFF38363C);

  // ---------------------------------------------------------------------------
  // Surface / Background  (light mode)
  // ---------------------------------------------------------------------------

  static const Color surfaceLight = Color(0xFFFFFBFE);
  static const Color onSurfaceLight = Color(0xFF1C1B1F);
  static const Color surfaceVariantLight = Color(0xFFE7E0EC);
  static const Color onSurfaceVariantLight = Color(0xFF49454F);
  static const Color surfaceContainerLowestLight = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowLight = Color(0xFFF7F2FA);
  static const Color surfaceContainerLight = Color(0xFFF3EDF7);
  static const Color surfaceContainerHighLight = Color(0xFFECE6F0);
  static const Color surfaceContainerHighestLight = Color(0xFFE6E0E9);

  // ---------------------------------------------------------------------------
  // Outline
  // ---------------------------------------------------------------------------

  static const Color outlineDark = Color(0xFF938F99);
  static const Color outlineVariantDark = Color(0xFF49454F);

  static const Color outlineLight = Color(0xFF79747E);
  static const Color outlineVariantLight = Color(0xFFCAC4D0);

  // ---------------------------------------------------------------------------
  // Error
  // ---------------------------------------------------------------------------

  static const Color errorDark = Color(0xFFF2B8B5);
  static const Color onErrorDark = Color(0xFF601410);
  static const Color errorContainerDark = Color(0xFF8C1D18);
  static const Color onErrorContainerDark = Color(0xFFF9DEDC);

  static const Color errorLight = Color(0xFFB3261E);
  static const Color onErrorLight = Color(0xFFFFFFFF);
  static const Color errorContainerLight = Color(0xFFF9DEDC);
  static const Color onErrorContainerLight = Color(0xFF410E0B);

  // ---------------------------------------------------------------------------
  // Inverse
  // ---------------------------------------------------------------------------

  static const Color inverseSurfaceDark = Color(0xFFE6E1E5);
  static const Color inverseOnSurfaceDark = Color(0xFF313033);
  static const Color inversePrimaryDark = Color(0xFF6550A6);

  static const Color inverseSurfaceLight = Color(0xFF313033);
  static const Color inverseOnSurfaceLight = Color(0xFFF4EFF4);
  static const Color inversePrimaryLight = Color(0xFFCFBCFF);

  // ---------------------------------------------------------------------------
  // Playback / Audio accent colors
  // ---------------------------------------------------------------------------

  /// Bright neon-purple accent used for the active playback indicator / seek
  /// thumb and waveform highlights.
  static const Color playbackAccent = Color(0xFFBB86FC);

  /// A subtler version for inactive waveform segments and buffered track.
  static const Color playbackAccentDim = Color(0xFF6650A4);

  /// Green dot / badge for "now playing" indicator.
  static const Color nowPlayingGreen = Color(0xFF66BB6A);

  /// Hi-Res / lossless quality badge color.
  static const Color hiResGold = Color(0xFFFFD54F);

  /// Lossy quality badge color.
  static const Color lossyGray = Color(0xFF9E9E9E);

  // ---------------------------------------------------------------------------
  // Scrim / Overlay
  // ---------------------------------------------------------------------------

  static const Color scrimDark = Color(0xFF000000);
  static const Color scrimLight = Color(0xFF000000);

  // ---------------------------------------------------------------------------
  // Pre-built ColorSchemes
  // ---------------------------------------------------------------------------

  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: primaryDark,
    onPrimary: onPrimaryDark,
    primaryContainer: primaryContainerDark,
    onPrimaryContainer: onPrimaryContainerDark,
    secondary: secondaryDark,
    onSecondary: onSecondaryDark,
    secondaryContainer: secondaryContainerDark,
    onSecondaryContainer: onSecondaryContainerDark,
    tertiary: tertiaryDark,
    onTertiary: onTertiaryDark,
    tertiaryContainer: tertiaryContainerDark,
    onTertiaryContainer: onTertiaryContainerDark,
    error: errorDark,
    onError: onErrorDark,
    errorContainer: errorContainerDark,
    onErrorContainer: onErrorContainerDark,
    surface: surfaceDark,
    onSurface: onSurfaceDark,
    surfaceContainerLowest: surfaceContainerLowestDark,
    surfaceContainerLow: surfaceContainerLowDark,
    surfaceContainer: surfaceContainerDark,
    surfaceContainerHigh: surfaceContainerHighDark,
    surfaceContainerHighest: surfaceContainerHighestDark,
    onSurfaceVariant: onSurfaceVariantDark,
    outline: outlineDark,
    outlineVariant: outlineVariantDark,
    inverseSurface: inverseSurfaceDark,
    onInverseSurface: inverseOnSurfaceDark,
    inversePrimary: inversePrimaryDark,
    scrim: scrimDark,
  );

  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: primaryLight,
    onPrimary: onPrimaryLight,
    primaryContainer: primaryContainerLight,
    onPrimaryContainer: onPrimaryContainerLight,
    secondary: secondaryLight,
    onSecondary: onSecondaryLight,
    secondaryContainer: secondaryContainerLight,
    onSecondaryContainer: onSecondaryContainerLight,
    tertiary: tertiaryLight,
    onTertiary: onTertiaryLight,
    tertiaryContainer: tertiaryContainerLight,
    onTertiaryContainer: onTertiaryContainerLight,
    error: errorLight,
    onError: onErrorLight,
    errorContainer: errorContainerLight,
    onErrorContainer: onErrorContainerLight,
    surface: surfaceLight,
    onSurface: onSurfaceLight,
    surfaceContainerLowest: surfaceContainerLowestLight,
    surfaceContainerLow: surfaceContainerLowLight,
    surfaceContainer: surfaceContainerLight,
    surfaceContainerHigh: surfaceContainerHighLight,
    surfaceContainerHighest: surfaceContainerHighestLight,
    onSurfaceVariant: onSurfaceVariantLight,
    outline: outlineLight,
    outlineVariant: outlineVariantLight,
    inverseSurface: inverseSurfaceLight,
    onInverseSurface: inverseOnSurfaceLight,
    inversePrimary: inversePrimaryLight,
    scrim: scrimLight,
  );
}
