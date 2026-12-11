import 'package:flutter/material.dart';

/// Brand tokens for Call Sheet: a "studio slate" palette. Deep midnight ink
/// for the call card, warm tungsten amber for actions, and paper-like
/// surfaces in light mode that turn into a dim sound stage in dark mode.
@immutable
class SlatePalette extends ThemeExtension<SlatePalette> {
  const SlatePalette({
    required this.slateStart,
    required this.slateEnd,
    required this.ink,
    required this.inkMuted,
    required this.tungsten,
    required this.live,
    required this.cached,
    required this.timeline,
  });

  final Color slateStart;
  final Color slateEnd;
  final Color ink;
  final Color inkMuted;
  final Color tungsten;
  final Color live;
  final Color cached;
  final Color timeline;

  static const light = SlatePalette(
    slateStart: Color(0xff17233a),
    slateEnd: Color(0xff2c3d5c),
    ink: Color(0xfffbf3e0),
    inkMuted: Color(0xffd9c59c),
    tungsten: Color(0xffe0a23b),
    live: Color(0xff2e7d55),
    cached: Color(0xffa8620e),
    timeline: Color(0xffb26f1c),
  );

  static const dark = SlatePalette(
    slateStart: Color(0xff22314f),
    slateEnd: Color(0xff3a5079),
    ink: Color(0xfffbf3e0),
    inkMuted: Color(0xffd4bf93),
    tungsten: Color(0xfff1b65a),
    live: Color(0xff79d3a4),
    cached: Color(0xfff2b66b),
    timeline: Color(0xfff1b65a),
  );

  LinearGradient get slate => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [slateStart, slateEnd],
  );

  @override
  SlatePalette copyWith({
    Color? slateStart,
    Color? slateEnd,
    Color? ink,
    Color? inkMuted,
    Color? tungsten,
    Color? live,
    Color? cached,
    Color? timeline,
  }) => SlatePalette(
    slateStart: slateStart ?? this.slateStart,
    slateEnd: slateEnd ?? this.slateEnd,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    tungsten: tungsten ?? this.tungsten,
    live: live ?? this.live,
    cached: cached ?? this.cached,
    timeline: timeline ?? this.timeline,
  );

  @override
  SlatePalette lerp(SlatePalette? other, double t) {
    if (other == null) return this;
    return SlatePalette(
      slateStart: Color.lerp(slateStart, other.slateStart, t)!,
      slateEnd: Color.lerp(slateEnd, other.slateEnd, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      tungsten: Color.lerp(tungsten, other.tungsten, t)!,
      live: Color.lerp(live, other.live, t)!,
      cached: Color.lerp(cached, other.cached, t)!,
      timeline: Color.lerp(timeline, other.timeline, t)!,
    );
  }
}

extension SlateThemeContext on BuildContext {
  SlatePalette get slate =>
      Theme.of(this).extension<SlatePalette>() ?? SlatePalette.light;
}

ThemeData buildSheetTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xffb26f1c),
        brightness: brightness,
      ).copyWith(
        surface: light ? const Color(0xfffaf6ee) : const Color(0xff131822),
        surfaceContainerLowest: light ? Colors.white : const Color(0xff0e121a),
        surfaceContainerLow: light
            ? const Color(0xfff5efe3)
            : const Color(0xff1a202c),
        surfaceContainer: light
            ? const Color(0xfff0e8da)
            : const Color(0xff1f2633),
        surfaceContainerHigh: light
            ? const Color(0xffeae1d1)
            : const Color(0xff262e3c),
        surfaceContainerHighest: light
            ? const Color(0xffe3d8c6)
            : const Color(0xff2e3747),
        outlineVariant: light
            ? const Color(0xffded2bf)
            : const Color(0xff3a4456),
      );
  final radius = BorderRadius.circular(16);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    brightness: brightness,
  );
  final text = base.textTheme.copyWith(
    displayMedium: base.textTheme.displayMedium?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -1.5,
    ),
    headlineMedium: base.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
    ),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    ),
    labelLarge: base.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    ),
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: text,
    extensions: [light ? SlatePalette.light : SlatePalette.dark],
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(
        color: colors.onSurface,
        fontSize: 22,
        letterSpacing: -0.6,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(colors.outlineVariant),
      enabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary, 2),
      errorBorder: border(colors.error),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: border(colors.outlineVariant),
        enabledBorder: border(colors.outlineVariant),
      ),
      menuStyle: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: colors.outline),
        textStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.labelLarge,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: colors.surfaceContainerLow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelMedium?.copyWith(
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Icon(Icons.check_rounded)
            : null,
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: colors.primaryContainer,
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
  );
}
