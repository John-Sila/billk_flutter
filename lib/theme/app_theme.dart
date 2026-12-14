import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized design system for Billk Motolink.
///
/// UI/UX ONLY: this file contains no business logic and touches no
/// Firestore paths. It only changes how existing widgets *look* by
/// supplying richer ThemeData so every screen that already reads
/// `Theme.of(context)` (AppBar, Card, buttons, TextField, ...)
/// automatically picks up a consistent appearance.
///
/// Typography
///   • Plus Jakarta Sans  → headings, titles, buttons, big numbers,
///                          screen titles, drawer labels
///   • Inter              → body text, form fields, captions, small labels
class AppTheme {
  AppTheme._();

  // ── Brand ──────────────────────────────────────────────────────────────
  static const Color _seed = Color(0xFF0F766E); // deep teal (brand)
  static const Color _successColor = Color(0xFF2E7D32);
  static const Color _warningColor = Color(0xFFB26A00);
  static const Color _dangerColor = Color(0xFFC62828);

  /// Const-safe brand colours (usable inside `const` widgets).
  static const Color brand = Color(0xFF0F766E);
  static const Color brandDeep = Color(0xFF0B5A54);
  static const Color brandSoft = Color(0xFFD5F0EB);
  static const Color accent = Color(0xFF4F46E5);

  static Color get success => _successColor;
  static Color get warning => _warningColor;
  static Color get danger => _dangerColor;

  // ── Shape & spacing tokens ─────────────────────────────────────────────
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 20;

  /// Tiny page gutter used everywhere instead of generous side margins.
  static const double gutter = 8;

  /// Standard page padding (tiny margins on the sides).
  static const EdgeInsets pagePadding =
      EdgeInsets.symmetric(horizontal: gutter, vertical: 8);

  /// Surface treatment for page headers that should fade into the page body.
  static LinearGradient surfaceHeaderGradient(ThemeData theme) =>
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          theme.colorScheme.surfaceContainerLow,
          theme.scaffoldBackgroundColor,
        ],
      );

  // ── Chart palette (also used for pies, bars and lines) ────────────────
  static List<Color> chartPalette(ColorScheme s) => [
        s.primary,
        const Color(0xFF6366F1), // indigo
        const Color(0xFFF59E0B), // amber
        const Color(0xFFF43F5E), // rose
        const Color(0xFF0EA5E9), // sky
        const Color(0xFF8B5CF6), // violet
        const Color(0xFF84CC16), // lime
      ];

  // ── Fonts ──────────────────────────────────────────────────────────────
  /// Plus Jakarta Sans for headings / titles / buttons / big numbers.
  static TextStyle heading({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? letterSpacing,
    double? height,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing ?? -0.2,
        height: height,
      );

  /// Inter for body text, fields, captions and small labels.
  static TextStyle body({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
    double? height,
  }) =>
      GoogleFonts.inter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );

  /// Big numbers (dashboard tiles, KPIs) — Jakarta, heavy, tabular.
  static TextStyle number({
    double fontSize = 26,
    FontWeight fontWeight = FontWeight.w800,
    Color? color,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: -0.6,
        height: 1.1,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  /// Hand-tuned palette on top of the seeded scheme.
  static ColorScheme _scheme(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    if (brightness == Brightness.dark) {
      return base.copyWith(
        primary: const Color(0xFF4FD1C0),
        onPrimary: const Color(0xFF00201C),
        primaryContainer: const Color(0xFF0F4F48),
        onPrimaryContainer: const Color(0xFFB8F2E9),
        secondary: const Color(0xFF818CF8),
        onSecondary: const Color(0xFF14123D),
        tertiary: const Color(0xFFFBBF24),
        onTertiary: const Color(0xFF3B2A00),
        surface: const Color(0xFF0F1715),
        onSurface: const Color(0xFFE6EEEC),
        onSurfaceVariant: const Color(0xFF9DB0AB),
        surfaceContainerLowest: const Color(0xFF0A100F),
        surfaceContainerLow: const Color(0xFF131C1A),
        surfaceContainer: const Color(0xFF172220),
        surfaceContainerHigh: const Color(0xFF1C2826),
        surfaceContainerHighest: const Color(0xFF243230),
        outline: const Color(0xFF5E706B),
        outlineVariant: const Color(0xFF26332F),
        surfaceTint: Colors.transparent,
      );
    }
    return base.copyWith(
      primary: const Color(0xFF0F766E),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD5F0EB),
      onPrimaryContainer: const Color(0xFF053B35),
      secondary: const Color(0xFF4F46E5),
      onSecondary: Colors.white,
      tertiary: const Color(0xFFD97706),
      onTertiary: Colors.white,
      surface: Colors.white,
      onSurface: const Color(0xFF0F1A17),
      onSurfaceVariant: const Color(0xFF55655F),
      surfaceContainerLowest: const Color(0xFFF2F6F5),
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFF7FAF9),
      surfaceContainerHigh: const Color(0xFFEEF3F1),
      surfaceContainerHighest: const Color(0xFFE8EEEC),
      outline: const Color(0xFF8A9A95),
      outlineVariant: const Color(0xFFDFE7E4),
      surfaceTint: Colors.transparent,
    );
  }

  /// Status-bar icon style for the given brightness (transparent bar).
  static SystemUiOverlayStyle overlayFor(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
  }

  /// Full type scale. Jakarta = display/headline/title, Inter = body/label.
  static TextTheme _textTheme(ColorScheme c) {
    final on = c.onSurface;
    final soft = c.onSurfaceVariant;
    return TextTheme(
      displayLarge: heading(fontSize: 52, fontWeight: FontWeight.w800, color: on, letterSpacing: -1.6, height: 1.05),
      displayMedium: heading(fontSize: 42, fontWeight: FontWeight.w800, color: on, letterSpacing: -1.2, height: 1.08),
      displaySmall: heading(fontSize: 34, fontWeight: FontWeight.w800, color: on, letterSpacing: -0.9, height: 1.1),
      headlineLarge: heading(fontSize: 30, fontWeight: FontWeight.w800, color: on, letterSpacing: -0.8, height: 1.15),
      headlineMedium: heading(fontSize: 25, fontWeight: FontWeight.w700, color: on, letterSpacing: -0.6, height: 1.18),
      headlineSmall: heading(fontSize: 21, fontWeight: FontWeight.w700, color: on, letterSpacing: -0.4, height: 1.22),
      titleLarge: heading(fontSize: 19, fontWeight: FontWeight.w700, color: on, letterSpacing: -0.3, height: 1.25),
      titleMedium: heading(fontSize: 16, fontWeight: FontWeight.w600, color: on, letterSpacing: -0.2, height: 1.3),
      titleSmall: heading(fontSize: 14, fontWeight: FontWeight.w600, color: on, letterSpacing: -0.1, height: 1.3),
      bodyLarge: body(fontSize: 15.5, color: on, height: 1.45),
      bodyMedium: body(fontSize: 14, color: on, height: 1.45),
      bodySmall: body(fontSize: 12.5, color: soft, height: 1.4),
      labelLarge: body(fontSize: 14, fontWeight: FontWeight.w600, color: on, letterSpacing: 0.1),
      labelMedium: body(fontSize: 12.5, fontWeight: FontWeight.w500, color: soft, letterSpacing: 0.2),
      labelSmall: body(fontSize: 11, fontWeight: FontWeight.w500, color: soft, letterSpacing: 0.3),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = _scheme(brightness);
    final textTheme = _textTheme(colorScheme);

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surfaceContainerLowest,
      visualDensity: VisualDensity.compact,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeSlideTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: _FadeSlideTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: _FadeSlideTransitionsBuilder(),
        },
      ),
    );

    final buttonText = heading(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.1);
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm));
    const buttonPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 13);

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: base.scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: overlayFor(brightness),
        centerTitle: false,
        titleSpacing: 12,
        titleTextStyle: heading(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: colorScheme.onSurface,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurface),
      ),

      drawerTheme: DrawerThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(radiusLg)),
        ),
      ),

      // Titles inside ListTiles (incl. drawer labels) use Jakarta;
      // subtitles stay Inter.
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.onSurfaceVariant,
        textColor: colorScheme.onSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        titleTextStyle: heading(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
          letterSpacing: -0.1,
        ),
        subtitleTextStyle: body(fontSize: 12.5, color: colorScheme.onSurfaceVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
      ),

      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 4),
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.4 : 0.06),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerHighest,
        labelStyle: body(fontSize: 12.5, fontWeight: FontWeight.w500, color: colorScheme.onSurfaceVariant),
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
          side: BorderSide(color: colorScheme.outline),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          textStyle: buttonText.copyWith(fontWeight: FontWeight.w600),
        ),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            heading(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        fillColor: isDark ? colorScheme.surfaceContainerHigh : colorScheme.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
        labelStyle: body(fontSize: 14, color: colorScheme.onSurfaceVariant),
        floatingLabelStyle: body(fontSize: 13, fontWeight: FontWeight.w600, color: colorScheme.primary),
        hintStyle: body(fontSize: 14, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7)),
        helperStyle: body(fontSize: 12, color: colorScheme.onSurfaceVariant),
        errorStyle: body(fontSize: 12, color: colorScheme.error),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
        titleTextStyle: heading(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        ),
        contentTextStyle: body(fontSize: 14.5, color: colorScheme.onSurfaceVariant, height: 1.45),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: body(fontSize: 14, color: colorScheme.onSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: body(fontSize: 14, color: colorScheme.onInverseSurface),
        insetPadding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
        elevation: 4,
      ),

      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 16,
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        indicatorColor: colorScheme.primary,
        labelStyle: heading(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle: heading(fontSize: 14, fontWeight: FontWeight.w600),
        dividerColor: colorScheme.outlineVariant,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          heading(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
      ),

      // Collapsibles: plain shapes so the tile sizes itself and always
      // animates to its full height (the old IntrinsicHeight wrappers
      // are what made tiles open only halfway).
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        iconColor: colorScheme.primary,
        collapsedIconColor: colorScheme.onSurfaceVariant,
        textColor: colorScheme.onSurface,
        collapsedTextColor: colorScheme.onSurface,
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 2,
        extendedTextStyle: buttonText,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
      ),

      tooltipTheme: TooltipThemeData(
        textStyle: body(fontSize: 12, color: colorScheme.onInverseSurface),
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(8),
        ),
      ),

      badgeTheme: BadgeThemeData(
        backgroundColor: colorScheme.error,
        textColor: colorScheme.onError,
        textStyle: body(fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Short fade + 4% upward slide — page pushes on Android / desktop
/// (skill guidance: screen transitions 250-350ms, easeOutCubic).
class _FadeSlideTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeSlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Small shared status-color helper so pages that show
/// present/absent/success/warning/error states use one
/// consistent palette instead of ad-hoc Colors.green/red.
class AppStatusColors {
  AppStatusColors._();

  static Color present(ColorScheme scheme) => AppTheme.success;
  static Color absent(ColorScheme scheme) => AppTheme.danger;
  static Color pending(ColorScheme scheme) => AppTheme.warning;
}
