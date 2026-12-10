import 'package:flutter/material.dart';

/// Visual identity v2 (docs/DISENO.md, "Identidad visual (v2, estilo fintech moderno)").
/// Widgets read colors through [AppPalette] (`context.palette`) so they follow the active theme.
abstract final class AppColors {
  static const primary = Color(0xFF0F766E);
  static const accent = Color(0xFF14B8A6);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFE3F5F2);
  static const onPrimaryContainer = Color(0xFF0B5A54);

  static const success = Color(0xFF15803D);
  static const successBg = Color(0xFFE8F7EE);
  static const warning = Color(0xFFB45309);
  static const warningBg = Color(0xFFFFF4E0);
  static const danger = Color(0xFFB91C1C);
  static const dangerBg = Color(0xFFFDECEC);

  static const text = Color(0xFF0B1220);
  static const textSecondary = Color(0xFF5B6676);
  static const border = Color(0xFFE6EAF0);
  static const background = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceElevated = Color(0xFFF0F3F7);
  static const chartMuted = Color(0xFFC9D2DE);

  static const heroGradient = [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)];
}

/// Dark counterparts: same teal family on near-black neutrals; status colors lightened so text keeps
/// AA contrast on dark surfaces.
abstract final class AppDarkColors {
  static const primary = Color(0xFF2DD4BF);
  static const accent = Color(0xFF5EEAD4);
  static const onPrimary = Color(0xFF042F2E);
  static const primaryContainer = Color(0xFF0E2B29);
  static const onPrimaryContainer = Color(0xFF99F6E4);

  static const success = Color(0xFF4ADE80);
  static const successBg = Color(0xFF0F2A1B);
  static const warning = Color(0xFFFBBF24);
  static const warningBg = Color(0xFF2B2110);
  static const danger = Color(0xFFF87171);
  static const dangerBg = Color(0xFF2E1416);

  static const text = Color(0xFFE8EDF3);
  static const textSecondary = Color(0xFF94A3B8);
  static const border = Color(0xFF232D3B);
  static const background = Color(0xFF0B0F14);
  static const surface = Color(0xFF121821);
  static const surfaceElevated = Color(0xFF1A2230);
  static const chartMuted = Color(0xFF4A586C);

  static const heroGradient = [Color(0xFF115E59), Color(0xFF0F766E), Color(0xFF0F766E)];
}

/// Background / foreground pair for initials avatars.
@immutable
class AvatarTone {
  const AvatarTone(this.background, this.foreground);
  final Color background;
  final Color foreground;
}

/// 8 soft tones; the avatar picks one from a hash of the client's name.
const lightAvatarTones = [
  AvatarTone(Color(0xFFDDF4EF), Color(0xFF0F5F58)), // teal
  AvatarTone(Color(0xFFE0ECFF), Color(0xFF1D4ED8)), // blue
  AvatarTone(Color(0xFFEDE7FE), Color(0xFF6D28D9)), // violet
  AvatarTone(Color(0xFFFCE7F3), Color(0xFFBE185D)), // pink
  AvatarTone(Color(0xFFFFEDD5), Color(0xFFC2410C)), // orange
  AvatarTone(Color(0xFFFEF3C7), Color(0xFF92400E)), // amber
  AvatarTone(Color(0xFFE2F5E4), Color(0xFF166534)), // green
  AvatarTone(Color(0xFFE6EBF2), Color(0xFF334155)), // slate
];

const darkAvatarTones = [
  AvatarTone(Color(0xFF113532), Color(0xFF5EEAD4)),
  AvatarTone(Color(0xFF16284A), Color(0xFF93C5FD)),
  AvatarTone(Color(0xFF261D45), Color(0xFFC4B5FD)),
  AvatarTone(Color(0xFF3A1730), Color(0xFFF9A8D4)),
  AvatarTone(Color(0xFF3A2112), Color(0xFFFDBA74)),
  AvatarTone(Color(0xFF332812), Color(0xFFFCD34D)),
  AvatarTone(Color(0xFF13301C), Color(0xFF86EFAC)),
  AvatarTone(Color(0xFF222B38), Color(0xFFCBD5E1)),
];

/// Semantic colors of the active theme. Use `context.palette` in widgets instead of [AppColors].
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.accent,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.success,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.text,
    required this.textSecondary,
    required this.border,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.chartMuted,
    required this.heroGradient,
    required this.avatarTones,
  });

  static const light = AppPalette(
    primary: AppColors.primary,
    accent: AppColors.accent,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primaryContainer,
    onPrimaryContainer: AppColors.onPrimaryContainer,
    success: AppColors.success,
    successBg: AppColors.successBg,
    warning: AppColors.warning,
    warningBg: AppColors.warningBg,
    danger: AppColors.danger,
    dangerBg: AppColors.dangerBg,
    text: AppColors.text,
    textSecondary: AppColors.textSecondary,
    border: AppColors.border,
    background: AppColors.background,
    surface: AppColors.surface,
    surfaceElevated: AppColors.surfaceElevated,
    chartMuted: AppColors.chartMuted,
    heroGradient: AppColors.heroGradient,
    avatarTones: lightAvatarTones,
  );

  static const dark = AppPalette(
    primary: AppDarkColors.primary,
    accent: AppDarkColors.accent,
    onPrimary: AppDarkColors.onPrimary,
    primaryContainer: AppDarkColors.primaryContainer,
    onPrimaryContainer: AppDarkColors.onPrimaryContainer,
    success: AppDarkColors.success,
    successBg: AppDarkColors.successBg,
    warning: AppDarkColors.warning,
    warningBg: AppDarkColors.warningBg,
    danger: AppDarkColors.danger,
    dangerBg: AppDarkColors.dangerBg,
    text: AppDarkColors.text,
    textSecondary: AppDarkColors.textSecondary,
    border: AppDarkColors.border,
    background: AppDarkColors.background,
    surface: AppDarkColors.surface,
    surfaceElevated: AppDarkColors.surfaceElevated,
    chartMuted: AppDarkColors.chartMuted,
    heroGradient: AppDarkColors.heroGradient,
    avatarTones: darkAvatarTones,
  );

  final Color primary;
  final Color accent;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color success;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;
  final Color text;
  final Color textSecondary;
  final Color border;
  final Color background;
  final Color surface;

  /// Raised / hover surface, also the track of progress bars and segmented controls.
  final Color surfaceElevated;
  final Color chartMuted;

  /// Brand gradient of hero cards (135°). Text on it is white.
  final List<Color> heroGradient;
  final List<AvatarTone> avatarTones;

  /// Hero text colors (white on the brand gradient in both themes).
  Color get onHero => Colors.white;
  Color get onHeroSecondary => const Color(0xE6FFFFFF);

  @override
  AppPalette copyWith({
    Color? primary,
    Color? accent,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? success,
    Color? successBg,
    Color? warning,
    Color? warningBg,
    Color? danger,
    Color? dangerBg,
    Color? text,
    Color? textSecondary,
    Color? border,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? chartMuted,
    List<Color>? heroGradient,
    List<AvatarTone>? avatarTones,
  }) =>
      AppPalette(
        primary: primary ?? this.primary,
        accent: accent ?? this.accent,
        onPrimary: onPrimary ?? this.onPrimary,
        primaryContainer: primaryContainer ?? this.primaryContainer,
        onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
        success: success ?? this.success,
        successBg: successBg ?? this.successBg,
        warning: warning ?? this.warning,
        warningBg: warningBg ?? this.warningBg,
        danger: danger ?? this.danger,
        dangerBg: dangerBg ?? this.dangerBg,
        text: text ?? this.text,
        textSecondary: textSecondary ?? this.textSecondary,
        border: border ?? this.border,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        surfaceElevated: surfaceElevated ?? this.surfaceElevated,
        chartMuted: chartMuted ?? this.chartMuted,
        heroGradient: heroGradient ?? this.heroGradient,
        avatarTones: avatarTones ?? this.avatarTones,
      );

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      primary: mix(primary, other.primary),
      accent: mix(accent, other.accent),
      onPrimary: mix(onPrimary, other.onPrimary),
      primaryContainer: mix(primaryContainer, other.primaryContainer),
      onPrimaryContainer: mix(onPrimaryContainer, other.onPrimaryContainer),
      success: mix(success, other.success),
      successBg: mix(successBg, other.successBg),
      warning: mix(warning, other.warning),
      warningBg: mix(warningBg, other.warningBg),
      danger: mix(danger, other.danger),
      dangerBg: mix(dangerBg, other.dangerBg),
      text: mix(text, other.text),
      textSecondary: mix(textSecondary, other.textSecondary),
      border: mix(border, other.border),
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceElevated: mix(surfaceElevated, other.surfaceElevated),
      chartMuted: mix(chartMuted, other.chartMuted),
      heroGradient: [
        for (var i = 0; i < heroGradient.length; i++) mix(heroGradient[i], other.heroGradient[i]),
      ],
      avatarTones: [
        for (var i = 0; i < avatarTones.length; i++)
          AvatarTone(
            mix(avatarTones[i].background, other.avatarTones[i].background),
            mix(avatarTones[i].foreground, other.avatarTones[i].foreground),
          ),
      ],
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// Colors of the active theme (light palette if the theme has no [AppPalette]).
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  /// True when the system asks for reduced motion; animations then jump to their end state.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}

abstract final class AppRadius {
  static const card = 20.0;
  static const field = 14.0;
  static const sheet = 28.0;
  static const chip = 999.0;
}

/// Spacing scale (multiples of 4).
abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;

  /// Horizontal padding of pages.
  static const page = 16.0;
}

abstract final class AppMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 220);
  static const curve = Cubic(0.2, 0.8, 0.2, 1);
}

abstract final class AppFonts {
  /// Headings and figures (600–800).
  static const heading = 'PlusJakartaSans';

  /// Body text (400–500).
  static const body = 'Inter';
}

/// Shadow for floating elements only (FAB, sheets, hero).
const floatingShadow = [BoxShadow(color: Color(0x140F172A), blurRadius: 24, offset: Offset(0, 8))];

/// Tabular (fixed width) digits so amounts line up in columns.
const tabularFigures = [FontFeature.tabularFigures()];

/// Small uppercase label (12, 0.04em, secondary): "POR COBRAR HOY".
TextStyle overlineStyle(BuildContext context, {Color? color}) => TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      height: 1.3,
      color: color ?? context.palette.textSecondary,
    );

/// Figure style (Plus Jakarta Sans, tabular digits).
TextStyle figureStyle({double size = 16, FontWeight weight = FontWeight.w700, Color? color}) => TextStyle(
      fontFamily: AppFonts.heading,
      fontSize: size,
      fontWeight: weight,
      fontFeatures: tabularFigures,
      letterSpacing: size >= 24 ? -0.5 : -0.1,
      height: 1.15,
      color: color,
    );

ThemeData buildAppTheme() => _buildTheme(AppPalette.light, Brightness.light);

ThemeData buildDarkAppTheme() => _buildTheme(AppPalette.dark, Brightness.dark);

TextTheme _textTheme(AppPalette p) {
  TextStyle heading(double size, FontWeight weight, {double spacing = -0.2, double height = 1.2}) => TextStyle(
        fontFamily: AppFonts.heading,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: height,
        color: p.text,
      );
  TextStyle body(double size, FontWeight weight, {Color? color, double height = 1.4, double spacing = 0}) => TextStyle(
        fontFamily: AppFonts.body,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
        color: color ?? p.text,
      );
  return TextTheme(
    displayLarge: heading(40, FontWeight.w800, spacing: -1),
    displayMedium: heading(38, FontWeight.w800, spacing: -1),
    displaySmall: heading(36, FontWeight.w800, spacing: -0.8),
    headlineLarge: heading(30, FontWeight.w800, spacing: -0.6),
    headlineMedium: heading(28, FontWeight.w800, spacing: -0.6),
    headlineSmall: heading(24, FontWeight.w700, spacing: -0.4),
    titleLarge: heading(20, FontWeight.w700, spacing: -0.3),
    titleMedium: heading(16, FontWeight.w700, spacing: -0.1),
    titleSmall: body(14, FontWeight.w600),
    bodyLarge: body(15, FontWeight.w400),
    bodyMedium: body(14, FontWeight.w400),
    bodySmall: body(12.5, FontWeight.w400, color: p.textSecondary),
    labelLarge: body(14, FontWeight.w600, height: 1.2),
    labelMedium: body(12.5, FontWeight.w600, height: 1.2),
    labelSmall: body(11, FontWeight.w600, height: 1.2, spacing: 0.3),
  );
}

ThemeData _buildTheme(AppPalette p, Brightness brightness) {
  final light = brightness == Brightness.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    primaryContainer: p.primaryContainer,
    onPrimaryContainer: p.onPrimaryContainer,
    secondary: p.primary,
    onSecondary: p.onPrimary,
    secondaryContainer: p.primaryContainer,
    onSecondaryContainer: p.onPrimaryContainer,
    error: p.danger,
    onError: light ? Colors.white : p.dangerBg,
    errorContainer: p.dangerBg,
    onErrorContainer: p.danger,
    surface: p.surface,
    onSurface: p.text,
    onSurfaceVariant: p.textSecondary,
    outline: p.border,
    outlineVariant: p.border,
    surfaceContainerLowest: light ? p.surface : p.background,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
    surfaceContainerHighest: p.surfaceElevated,
    inverseSurface: light ? const Color(0xFF111827) : p.text,
    onInverseSurface: light ? Colors.white : p.background,
    inversePrimary: light ? AppDarkColors.primary : AppColors.primary,
    shadow: const Color(0xFF0F172A),
  );

  final text = _textTheme(p);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppFonts.body,
    textTheme: text,
    extensions: [p],
    splashFactory: InkSparkle.splashFactory,
  );
  final fieldShape = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.field),
    borderSide: BorderSide(color: p.border),
  );
  const pill = StadiumBorder();
  const minButton = Size(48, 48);
  const buttonText = TextStyle(fontFamily: AppFonts.body, fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: 0);

  return base.copyWith(
    scaffoldBackgroundColor: p.background,
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      iconTheme: IconThemeData(color: p.text, size: 22),
      actionsIconTheme: IconThemeData(color: p.text, size: 22),
    ),
    iconTheme: IconThemeData(color: p.textSecondary, size: 22),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: p.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      border: fieldShape,
      enabledBorder: fieldShape,
      disabledBorder: fieldShape,
      focusedBorder: fieldShape.copyWith(borderSide: BorderSide(color: p.primary, width: 1.6)),
      errorBorder: fieldShape.copyWith(borderSide: BorderSide(color: p.danger)),
      focusedErrorBorder: fieldShape.copyWith(borderSide: BorderSide(color: p.danger, width: 1.6)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: TextStyle(color: p.textSecondary, fontSize: 14),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.error)
              ? p.danger
              : states.contains(WidgetState.focused)
                  ? p.primary
                  : p.textSecondary,
          fontWeight: FontWeight.w500,
        ),
      ),
      hintStyle: TextStyle(color: p.textSecondary, fontSize: 14),
      prefixIconColor: p.textSecondary,
      suffixIconColor: p.textSecondary,
      errorStyle: TextStyle(color: p.danger, fontSize: 12.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minButton,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: pill,
        textStyle: buttonText,
        elevation: 0,
        disabledBackgroundColor: p.surfaceElevated,
        disabledForegroundColor: p.textSecondary,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(minimumSize: minButton, shape: pill, textStyle: buttonText, elevation: 0),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minButton,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: pill,
        foregroundColor: p.text,
        backgroundColor: p.surface,
        side: BorderSide(color: p.border),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: minButton, shape: pill, foregroundColor: p.primary, textStyle: buttonText),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: minButton, foregroundColor: p.text),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: p.onPrimary,
      elevation: 3,
      focusElevation: 3,
      hoverElevation: 4,
      highlightElevation: 4,
      shape: const StadiumBorder(),
      extendedTextStyle: buttonText,
      sizeConstraints: const BoxConstraints.tightFor(width: 60, height: 60),
      iconSize: 26,
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: p.border),
      backgroundColor: p.surface,
      selectedColor: p.primaryContainer,
      labelStyle: TextStyle(fontFamily: AppFonts.body, fontSize: 13, fontWeight: FontWeight.w600, color: p.text),
      secondaryLabelStyle: TextStyle(fontFamily: AppFonts.body, fontSize: 13, fontWeight: FontWeight.w600, color: p.onPrimaryContainer),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: p.surface,
      indicatorColor: p.primaryContainer,
      indicatorShape: const StadiumBorder(),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected) ? p.onPrimaryContainer : p.textSecondary,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? p.text : p.textSecondary,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: light ? const Color(0xFFCBD3DD) : const Color(0xFF3A4658),
      dragHandleSize: const Size(40, 4),
      elevation: 0,
      modalElevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium?.copyWith(color: p.textSecondary),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      headerHeadlineStyle: text.headlineSmall,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x330F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field), side: BorderSide(color: p.border)),
      textStyle: text.bodyMedium,
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      iconColor: p.textSecondary,
      titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      subtitleTextStyle: text.bodySmall,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.onPrimary : p.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.primary : p.surfaceElevated,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.primary : p.border,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary, linearTrackColor: p.surfaceElevated),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(fontFamily: AppFonts.body, color: scheme.onInverseSurface, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.field)),
      elevation: 4,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: scheme.inverseSurface, borderRadius: BorderRadius.circular(8)),
      textStyle: TextStyle(color: scheme.onInverseSurface, fontSize: 12),
    ),
  );
}
