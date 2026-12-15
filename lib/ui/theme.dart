// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';

/// 纸墨主题：低饱和青墨种子色 + 温润纸感中性 surface，浅色 / 深色两套。
///
/// 遵循 SPEC 2.2：
/// * 浅色底 #F8F7F4、容器 #F1EFEA、细描边 #E2DFD7、主字 #1C1B19；
/// * 深色底 #141413、容器 #1D1D1B、细描边 #2E2D2A；
/// * 卡片 elevation 0，1px outlineVariant 细边框；
/// * 应用字体以 LXGWNeoXiHei 作为 CJK 回退。
class LyricsBookTheme {
  const LyricsBookTheme._();

  static const Color seed = Color(0xFF3A4E6C);

  static const Color lightSurface = Color(0xFFF8F7F4);
  static const Color lightContainer = Color(0xFFF1EFEA);
  static const Color lightOutline = Color(0xFFE2DFD7);
  static const Color lightInk = Color(0xFF1C1B19);

  static const Color darkSurface = Color(0xFF141413);
  static const Color darkContainer = Color(0xFF1D1D1B);
  static const Color darkOutline = Color(0xFF2E2D2A);
  static const Color darkInk = Color(0xFFECE9E2);

  static const String defaultCjkFontFamily = 'LXGWNeoXiHei';
  static const String ipaCjkFontFamily = 'IPAexGothic';
  static const String cjkFontFamily = defaultCjkFontFamily;

  static ThemeData light({String cjkFontFamily = defaultCjkFontFamily}) =>
      _build(Brightness.light, cjkFontFamily: cjkFontFamily);

  static ThemeData dark({String cjkFontFamily = defaultCjkFontFamily}) =>
      _build(Brightness.dark, cjkFontFamily: cjkFontFamily);

  static ThemeData _build(
    Brightness brightness, {
    required String cjkFontFamily,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: brightness,
        ).copyWith(
          surface: isDark ? darkSurface : lightSurface,
          surfaceContainerLowest: isDark
              ? const Color(0xFF0F0F0E)
              : const Color(0xFFFBFAF7),
          surfaceContainerLow: isDark ? darkContainer : lightContainer,
          surfaceContainer: isDark ? darkContainer : lightContainer,
          surfaceContainerHigh: isDark
              ? const Color(0xFF242422)
              : const Color(0xFFEAE7E0),
          surfaceContainerHighest: isDark
              ? const Color(0xFF2E2E2A)
              : const Color(0xFFE4E1D8),
          outlineVariant: isDark ? darkOutline : lightOutline,
          outline: isDark ? const Color(0xFF4A4842) : const Color(0xFFC9C5BB),
          onSurface: isDark ? darkInk : lightInk,
          onSurfaceVariant: isDark
              ? const Color(0xFFB5B0A6)
              : const Color(0xFF6B675F),
          surfaceTint: isDark ? darkSurface : lightSurface,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    final fallback = <String>[cjkFontFamily];
    final typography = base.textTheme.apply(
      fontFamilyFallback: fallback,
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: scheme.outlineVariant, width: 1),
    );

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: typography,
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: border,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: typography.titleMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.surfaceContainerHigh,
        selectedIconTheme: IconThemeData(color: scheme.onSurface),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 12,
          fontFamily: cjkFontFamily,
          fontFamilyFallback: fallback,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          fontFamily: cjkFontFamily,
          fontFamilyFallback: fallback,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.surfaceContainerHigh,
        labelTextStyle: WidgetStatePropertyAll<TextStyle>(
          TextStyle(
            color: scheme.onSurface,
            fontSize: 12,
            fontFamily: cjkFontFamily,
            fontFamilyFallback: fallback,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.primary, width: 1.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: scheme.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          side: BorderSide(color: scheme.outlineVariant),
          selectedBackgroundColor: scheme.surfaceContainerHighest,
          selectedForegroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.onSurfaceVariant,
        inactiveTrackColor: scheme.outlineVariant,
        thumbColor: scheme.onSurface,
        overlayColor: scheme.onSurface.withValues(alpha: 0.08),
        trackHeight: 2,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest;
        }),
      ),
    );
  }
}
