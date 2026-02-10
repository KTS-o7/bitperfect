import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Provides the dark (default) and light [ThemeData] for BitPerfect.
///
/// Both themes use Material 3 and share common component-theme overrides
/// tailored for a music streaming experience (cards for albums, sliders for
/// seekbars, bottom sheets for queue/lyrics, etc.).
abstract final class AppTheme {
  // ---------------------------------------------------------------------------
  // Dark theme  (default)
  // ---------------------------------------------------------------------------

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: AppColors.darkScheme,

    // -- Scaffold ---------------------------------------------------------------
    scaffoldBackgroundColor: AppColors.surfaceDark,

    // -- Typography -------------------------------------------------------------
    textTheme: _buildTextTheme(Brightness.dark),

    // -- AppBar -----------------------------------------------------------------
    appBarTheme: const AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.onSurfaceDark,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: AppColors.onSurfaceDark,
      ),
    ),

    // -- Card -------------------------------------------------------------------
    cardTheme: CardThemeData(
      elevation: 0,
      color: AppColors.surfaceContainerDark,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    ),

    // -- BottomSheet -------------------------------------------------------------
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surfaceContainerDark,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.surfaceContainerDark,
      showDragHandle: true,
      dragHandleColor: AppColors.outlineDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),

    // -- BottomNavigationBar ----------------------------------------------------
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.surfaceContainerDark,
      selectedItemColor: AppColors.primaryDark,
      unselectedItemColor: AppColors.onSurfaceVariantDark,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),

    // -- NavigationBar (M3) -----------------------------------------------------
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surfaceContainerDark,
      indicatorColor: AppColors.primaryContainerDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurfaceDark,
          );
        }
        return const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.onSurfaceVariantDark,
        );
      }),
    ),

    // -- Slider (seekbar) -------------------------------------------------------
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.playbackAccent,
      inactiveTrackColor: AppColors.playbackAccentDim.withValues(alpha: 0.38),
      thumbColor: AppColors.playbackAccent,
      overlayColor: AppColors.playbackAccent.withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      trackShape: const RoundedRectSliderTrackShape(),
      valueIndicatorColor: AppColors.primaryContainerDark,
      valueIndicatorTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.onPrimaryContainerDark,
      ),
    ),

    // -- IconButton ---------------------------------------------------------------
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.onSurfaceDark,
      ),
    ),

    // -- ListTile ----------------------------------------------------------------
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.onSurfaceVariantDark,
      textColor: AppColors.onSurfaceDark,
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
    ),

    // -- Divider ----------------------------------------------------------------
    dividerTheme: const DividerThemeData(
      color: AppColors.outlineVariantDark,
      thickness: 0.5,
      space: 0,
    ),

    // -- Chip (genre tags, quality badges) --------------------------------------
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceContainerHighDark,
      selectedColor: AppColors.primaryContainerDark,
      labelStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.onSurfaceDark,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    ),

    // -- Dialog -----------------------------------------------------------------
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceContainerHighDark,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.onSurfaceDark,
      ),
    ),

    // -- SnackBar ----------------------------------------------------------------
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.inverseSurfaceDark,
      contentTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.inverseOnSurfaceDark,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      behavior: SnackBarBehavior.floating,
    ),

    // -- ProgressIndicator -------------------------------------------------------
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.playbackAccent,
      linearTrackColor: AppColors.surfaceContainerHighDark,
    ),
  );

  // ---------------------------------------------------------------------------
  // Light theme
  // ---------------------------------------------------------------------------

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: AppColors.lightScheme,

    // -- Scaffold ---------------------------------------------------------------
    scaffoldBackgroundColor: AppColors.surfaceLight,

    // -- Typography -------------------------------------------------------------
    textTheme: _buildTextTheme(Brightness.light),

    // -- AppBar -----------------------------------------------------------------
    appBarTheme: const AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.onSurfaceLight,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: AppColors.onSurfaceLight,
      ),
    ),

    // -- Card -------------------------------------------------------------------
    cardTheme: CardThemeData(
      elevation: 0,
      color: AppColors.surfaceContainerLight,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    ),

    // -- BottomSheet -------------------------------------------------------------
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surfaceContainerLight,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.surfaceContainerLight,
      showDragHandle: true,
      dragHandleColor: AppColors.outlineLight,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),

    // -- BottomNavigationBar ----------------------------------------------------
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.surfaceContainerLight,
      selectedItemColor: AppColors.primaryLight,
      unselectedItemColor: AppColors.onSurfaceVariantLight,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),

    // -- NavigationBar (M3) -----------------------------------------------------
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surfaceContainerLight,
      indicatorColor: AppColors.primaryContainerLight,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurfaceLight,
          );
        }
        return const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.onSurfaceVariantLight,
        );
      }),
    ),

    // -- Slider (seekbar) -------------------------------------------------------
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.primaryLight,
      inactiveTrackColor: AppColors.primaryLight.withValues(alpha: 0.24),
      thumbColor: AppColors.primaryLight,
      overlayColor: AppColors.primaryLight.withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      trackShape: const RoundedRectSliderTrackShape(),
      valueIndicatorColor: AppColors.primaryContainerLight,
      valueIndicatorTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.onPrimaryContainerLight,
      ),
    ),

    // -- IconButton ---------------------------------------------------------------
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.onSurfaceLight,
      ),
    ),

    // -- ListTile ----------------------------------------------------------------
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.onSurfaceVariantLight,
      textColor: AppColors.onSurfaceLight,
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
    ),

    // -- Divider ----------------------------------------------------------------
    dividerTheme: const DividerThemeData(
      color: AppColors.outlineVariantLight,
      thickness: 0.5,
      space: 0,
    ),

    // -- Chip (genre tags, quality badges) --------------------------------------
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceContainerHighLight,
      selectedColor: AppColors.primaryContainerLight,
      labelStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.onSurfaceLight,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    ),

    // -- Dialog -----------------------------------------------------------------
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceContainerHighLight,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.onSurfaceLight,
      ),
    ),

    // -- SnackBar ----------------------------------------------------------------
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.inverseSurfaceLight,
      contentTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.inverseOnSurfaceLight,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      behavior: SnackBarBehavior.floating,
    ),

    // -- ProgressIndicator -------------------------------------------------------
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primaryLight,
      linearTrackColor: AppColors.surfaceContainerHighLight,
    ),
  );

  // ---------------------------------------------------------------------------
  // Shared text theme builder
  // ---------------------------------------------------------------------------

  /// Builds a [TextTheme] that uses Inter for UI text and a slightly tighter
  /// letter-spacing that suits music-app aesthetics (track titles, artist
  /// names, time codes, etc.).
  static TextTheme _buildTextTheme(Brightness brightness) {
    final Color baseColor = brightness == Brightness.dark
        ? AppColors.onSurfaceDark
        : AppColors.onSurfaceLight;

    final Color dimColor = brightness == Brightness.dark
        ? AppColors.onSurfaceVariantDark
        : AppColors.onSurfaceVariantLight;

    return TextTheme(
      // -- Display ---------------------------------------------------------------
      displayLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 57,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.25,
        color: baseColor,
      ),
      displayMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 45,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: baseColor,
      ),
      displaySmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 36,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: baseColor,
      ),

      // -- Headline (album titles, section headers) ------------------------------
      headlineLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        color: baseColor,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: baseColor,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: baseColor,
      ),

      // -- Title (track titles, page titles) -------------------------------------
      titleLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: baseColor,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        color: baseColor,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: baseColor,
      ),

      // -- Body (descriptions, lyrics, metadata) --------------------------------
      bodyLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.15,
        color: baseColor,
        height: 1.5,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.25,
        color: baseColor,
        height: 1.43,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.4,
        color: dimColor,
        height: 1.33,
      ),

      // -- Label (time codes, bitrate badges, mini-player text) ------------------
      labelLarge: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: baseColor,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: dimColor,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: dimColor,
      ),
    );
  }
}
