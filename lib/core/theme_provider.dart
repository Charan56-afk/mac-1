import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController {
  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(
    ThemeMode.dark,
  );

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool('isDarkMode') ?? true;
    themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
  }

  static void toggleTheme(bool isDark) async {
    themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', isDark);
  }

  static bool get isDarkMode => themeNotifier.value == ThemeMode.dark;
}

// ─── Dark Nebula Cinema Design Tokens ────────────────────────────────────────
class CineColors {
  // ── Backgrounds (layered depth system) ──────────────────────────────────────
  static const Color bgVoid       = Color(0xFF080810); // True void black — scaffold
  static const Color bgDepth      = Color(0xFF0E0C1A); // Deep layer — surfaces
  static const Color bgElevated   = Color(0xFF151228); // Elevated cards
  static const Color bgGlass      = Color(0xFF1C1938); // Glass fill

  // ── Legacy aliases (kept for backward compat) ───────────────────────────────
  static const Color bgDeep       = bgVoid;
  static const Color bgSurface    = bgDepth;
  static const Color bgCard       = bgElevated;

  // ── Primary Accents ─────────────────────────────────────────────────────────
  static const Color accentNebula = Color(0xFF7C5CFC); // Electric nebula violet
  static const Color accentEmber  = Color(0xFFFF6B35); // Ember orange — film reel warmth
  static const Color accentIce    = Color(0xFF4DFFEF); // Ice teal / cryogenic
  static const Color accentStar   = Color(0xFFFFD166); // Golden star
  static const Color accentCoral  = Color(0xFFFF4C7A); // Hot coral / rose

  // ── Legacy aliases ───────────────────────────────────────────────────────────
  static const Color accentViolet = accentNebula;
  static const Color accentGold   = accentStar;
  static const Color accentCyan   = accentIce;
  static const Color accentPink   = accentCoral;

  // ── Glass / Surface Layer ────────────────────────────────────────────────────
  static const Color glassBorder    = Color(0x14FFFFFF); // White 8% — subtle edge
  static const Color glassHighlight = Color(0x1EFFFFFF); // White 12% — top stroke
  static const Color glassFill      = Color(0x0CFFFFFF); // White 5% — fill
  static const Color glassShimmer   = Color(0x33FFFFFF); // White 20% — shimmer peak

  // ── Text ─────────────────────────────────────────────────────────────────────
  static const Color textPrimary   = Colors.white;
  static const Color textSecondary = Color(0xCCFFFFFF); // White 80%
  static const Color textMuted     = Color(0x80FFFFFF); // White 50%
  static const Color textDim       = Color(0x4DFFFFFF); // White 30%

  // ── Glow shadows ─────────────────────────────────────────────────────────────
  static Color glowNebula(double opacity) => accentNebula.withValues(alpha: opacity);
  static Color glowEmber(double opacity)  => accentEmber.withValues(alpha: opacity);
  static Color glowIce(double opacity)    => accentIce.withValues(alpha: opacity);
  static Color glowStar(double opacity)   => accentStar.withValues(alpha: opacity);
  static Color glowCoral(double opacity)  => accentCoral.withValues(alpha: opacity);
}

// ─── CineTheme — context-aware color helper ───────────────────────────────────
/// Use these instead of hardcoded hex colors so screens look correct in both
/// dark (default) and light modes.
class CineTheme {
  /// True when the current [context] is in dark mode.
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  // ── Scaffold / Page backgrounds ──────────────────────────────────────────────
  static Color scaffold(BuildContext context) => isDark(context)
      ? const Color(0xFF080810)
      : const Color(0xFFF3F0FF);

  static Color surface(BuildContext context) => isDark(context)
      ? const Color(0xFF0E0C1A)
      : const Color(0xFFFFFFFF);

  static Color card(BuildContext context) => isDark(context)
      ? const Color(0xFF151228)
      : const Color(0xFFFFFFFF);

  static Color cardAlt(BuildContext context) => isDark(context)
      ? const Color(0xFF1C1938)
      : const Color(0xFFF0EDFF);

  // ── Text colors ──────────────────────────────────────────────────────────────
  static Color textPrimary(BuildContext context) => isDark(context)
      ? Colors.white
      : const Color(0xFF12102A);

  static Color textSecondary(BuildContext context) => isDark(context)
      ? const Color(0xCCFFFFFF)
      : const Color(0xFF3A3562);

  static Color textMuted(BuildContext context) => isDark(context)
      ? const Color(0x80FFFFFF)
      : const Color(0xFF7B7AAA);

  static Color textDim(BuildContext context) => isDark(context)
      ? const Color(0x4DFFFFFF)
      : const Color(0xFFBBBBCC);

  // ── Border / divider ─────────────────────────────────────────────────────────
  static Color border(BuildContext context) => isDark(context)
      ? const Color(0x14FFFFFF)
      : const Color(0xFFE2DEFF);

  static Color borderStrong(BuildContext context) => isDark(context)
      ? const Color(0x30FFFFFF)
      : const Color(0xFFCCC8F0);

  // ── Glass fill ───────────────────────────────────────────────────────────────
  static Color glassFill(BuildContext context) => isDark(context)
      ? const Color(0x0CFFFFFF)
      : const Color(0x10FFFFFF);

  static Color glassHighlight(BuildContext context) => isDark(context)
      ? const Color(0x1EFFFFFF)
      : Colors.white.withValues(alpha: 0.85);

  // ── Overlay / dim ────────────────────────────────────────────────────────────
  static Color overlay(BuildContext context) => isDark(context)
      ? Colors.black.withValues(alpha: 0.45)
      : Colors.black.withValues(alpha: 0.08);

  // ── Header / AppBar background ───────────────────────────────────────────────
  static Color headerBg(BuildContext context) => isDark(context)
      ? const Color(0xFF0E0C1A).withValues(alpha: 0.92)
      : Colors.white.withValues(alpha: 0.92);

  // ── Input field background ───────────────────────────────────────────────────
  static Color inputFill(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.06)
      : Colors.white;

  static Color inputBorder(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.10)
      : const Color(0xFFDDD9FF);

  static Color hintText(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.38)
      : const Color(0xFFAAA8C8);

  // ── Bottom nav bar ───────────────────────────────────────────────────────────
  static Color navBackground(BuildContext context) => isDark(context)
      ? Colors.black.withValues(alpha: 0.10)
      : Colors.white.withValues(alpha: 0.18);

  static Color navBorder(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.14)
      : const Color(0xFFD8D4F4).withValues(alpha: 0.35);

  static Color navInactiveIcon(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.50)
      : const Color(0xFF7C5CFC).withValues(alpha: 0.45);

  static Color navActiveLabel(BuildContext context) => isDark(context)
      ? Colors.white
      : const Color(0xFF12102A);

  // ── Settings tiles ───────────────────────────────────────────────────────────
  static Color settingsTileBg(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.05)
      : Colors.white;

  static Color settingsTileBorder(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.07)
      : const Color(0xFFE8E5FF);

  static Color settingsCategoryBg(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.04)
      : Colors.white;

  static Color settingsCategoryBorder(BuildContext context) => isDark(context)
      ? Colors.white.withValues(alpha: 0.06)
      : const Color(0xFFE2DEFF);

  static Color dropdownBg(BuildContext context) => isDark(context)
      ? const Color(0xFF0F0F2A)
      : Colors.white;
}

// ─── App Theme ────────────────────────────────────────────────────────────────
class AppTheme {
  // ─── Light Theme ──────────────────────────────────────────────────────────
  static final lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: const Color(0xFFF3F0FF),
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF7C5CFC),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFEDE8FF),
      onPrimaryContainer: Color(0xFF12102A),
      secondary: Color(0xFFFF6B35),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFFECE5),
      onSecondaryContainer: Color(0xFF3D1500),
      tertiary: Color(0xFF0090A8),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFD0F8FF),
      onTertiaryContainer: Color(0xFF001F26),
      surface: Colors.white,
      onSurface: Color(0xFF12102A),
      surfaceContainerHighest: Color(0xFFF0EDFF),
      outline: Color(0xFFCCC8F0),
      outlineVariant: Color(0xFFE2DEFF),
      error: Color(0xFFFF4C7A),
      onError: Colors.white,
    ),
    textTheme: _buildTextTheme(isDark: false),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white.withValues(alpha: 0.95),
      surfaceTintColor: Colors.transparent,
      foregroundColor: const Color(0xFF12102A),
      elevation: 0,
      shadowColor: const Color(0xFF7C5CFC).withValues(alpha: 0.08),
      iconTheme: const IconThemeData(color: Color(0xFF7C5CFC)),
      titleTextStyle: GoogleFonts.outfit(
        color: const Color(0xFF12102A),
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shadowColor: const Color(0xFF7C5CFC).withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFE2DEFF), width: 1),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFDDD9FF), width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFDDD9FF), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF7C5CFC), width: 1.5),
      ),
      hintStyle: GoogleFonts.outfit(color: const Color(0xFFAAA8C8), fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFE2DEFF), space: 1),
    iconTheme: const IconThemeData(color: Color(0xFF7C5CFC)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? const Color(0xFF7C5CFC) : Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? const Color(0xFF7C5CFC).withValues(alpha: 0.4)
              : const Color(0xFFCCC8F0)),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Color(0xFF7C5CFC),
      unselectedItemColor: Color(0xFFAAA8C8),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFFF0EDFF),
      labelStyle: GoogleFonts.outfit(color: const Color(0xFF7C5CFC), fontSize: 12),
      side: const BorderSide(color: Color(0xFFDDD9FF)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF12102A),
      contentTextStyle: GoogleFonts.outfit(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: GoogleFonts.outfit(
        color: const Color(0xFF12102A), fontSize: 18, fontWeight: FontWeight.w700,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
  );

  // ─── Dark Theme ───────────────────────────────────────────────────────────
  static final darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: CineColors.bgVoid,
    colorScheme: const ColorScheme.dark(
      primary: CineColors.accentNebula,
      onPrimary: Colors.white,
      secondary: CineColors.accentEmber,
      onSecondary: Colors.white,
      tertiary: CineColors.accentIce,
      onTertiary: Colors.black,
      surface: CineColors.bgElevated,
      onSurface: Colors.white,
      error: CineColors.accentCoral,
      onError: Colors.white,
    ),
    textTheme: _buildTextTheme(isDark: true),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      iconTheme: IconThemeData(color: Colors.white),
    ),
    dividerTheme: const DividerThemeData(
      color: CineColors.glassBorder,
      space: 1,
    ),
    iconTheme: const IconThemeData(color: CineColors.textSecondary),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? const Color(0xFF00F0FF) : Colors.white70),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? const Color(0xFF00F0FF).withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.15)),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      selectedItemColor: CineColors.accentNebula,
      unselectedItemColor: CineColors.textMuted,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: CineColors.bgElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: CineColors.glassBorder, width: 1),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.06),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10), width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.10), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: CineColors.accentNebula, width: 1.5),
      ),
      hintStyle: GoogleFonts.outfit(color: const Color(0x66FFFFFF), fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF1C1938),
      contentTextStyle: GoogleFonts.outfit(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CineColors.bgElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: GoogleFonts.outfit(
        color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFF0E0C1A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
  );

  static TextTheme _buildTextTheme({required bool isDark}) {
    final base = isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final primaryColor  = isDark ? Colors.white : const Color(0xFF12102A);
    final secondColor   = isDark ? const Color(0xCCFFFFFF) : const Color(0xFF3A3562);
    final mutedColor    = isDark ? const Color(0x80FFFFFF) : const Color(0xFF888AAA);

    return GoogleFonts.outfitTextTheme(base).copyWith(
      // Display — large cinematic headings
      displayLarge: GoogleFonts.outfit(
        color: primaryColor, fontSize: 38, fontWeight: FontWeight.w800, letterSpacing: -0.5,
      ),
      displayMedium: GoogleFonts.outfit(
        color: primaryColor, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.3,
      ),
      displaySmall: GoogleFonts.outfit(
        color: primaryColor, fontSize: 24, fontWeight: FontWeight.w700,
      ),
      // Headlines
      headlineLarge: GoogleFonts.outfit(
        color: primaryColor, fontSize: 22, fontWeight: FontWeight.w700,
      ),
      headlineMedium: GoogleFonts.outfit(
        color: primaryColor, fontSize: 19, fontWeight: FontWeight.w600,
      ),
      headlineSmall: GoogleFonts.outfit(
        color: primaryColor, fontSize: 17, fontWeight: FontWeight.w600,
      ),
      // Titles
      titleLarge: GoogleFonts.outfit(
        color: primaryColor, fontSize: 18, fontWeight: FontWeight.w700,
      ),
      titleMedium: GoogleFonts.outfit(
        color: primaryColor, fontSize: 15, fontWeight: FontWeight.w600,
      ),
      titleSmall: GoogleFonts.outfit(
        color: secondColor, fontSize: 13, fontWeight: FontWeight.w600,
      ),
      // Body
      bodyLarge: GoogleFonts.outfit(
        color: primaryColor, fontSize: 16, fontWeight: FontWeight.w400, height: 1.6,
      ),
      bodyMedium: GoogleFonts.outfit(
        color: secondColor, fontSize: 14, fontWeight: FontWeight.w400, height: 1.5,
      ),
      bodySmall: GoogleFonts.outfit(
        color: mutedColor, fontSize: 12, fontWeight: FontWeight.w400, height: 1.4,
      ),
      // Labels
      labelLarge: GoogleFonts.outfit(
        color: primaryColor, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.3,
      ),
      labelMedium: GoogleFonts.outfit(
        color: secondColor, fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.3,
      ),
      labelSmall: GoogleFonts.outfit(
        color: mutedColor, fontSize: 10, fontWeight: FontWeight.w400, letterSpacing: 0.5,
      ),
    );
  }
}

// ─── Liquid Glass Box — Reusable Cinematic Container ─────────────────────────
/// The foundational container for all surfaces in the Dark Nebula Cinema design.
/// Applies a chromatic blur backdrop, layered gradient fill, and a dual-edge
/// highlight stroke (bright top-left, dim bottom-right) for a premium glass feel.
class LiquidGlassBox extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Color? fillColor;
  final Color? borderColor;
  final Color? glowColor;
  final double blurSigma;
  final List<BoxShadow>? shadows;
  final VoidCallback? onTap;

  const LiquidGlassBox({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.fillColor,
    this.borderColor,
    this.glowColor,
    this.blurSigma = 24,
    this.shadows,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fill   = fillColor   ?? CineColors.bgGlass;
    final border = borderColor ?? CineColors.glassBorder;
    final glow   = glowColor;

    final defaultShadows = [
      // Ambient layer
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.55),
        blurRadius: 24,
        spreadRadius: -4,
        offset: const Offset(0, 8),
      ),
      // Key shadow
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.35),
        blurRadius: 12,
        spreadRadius: -2,
        offset: const Offset(0, 4),
      ),
      // Glow (only when glowColor is given)
      if (glow != null)
        BoxShadow(
          color: glow.withValues(alpha: 0.25),
          blurRadius: 32,
          spreadRadius: -2,
          offset: const Offset(0, 0),
        ),
    ];

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.6, -0.7),
              radius: 1.6,
              colors: [
                fill.withValues(alpha: 0.18),
                fill.withValues(alpha: 0.08),
              ],
            ),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border(
              top:   BorderSide(color: CineColors.glassHighlight, width: 1.0),
              left:  BorderSide(color: CineColors.glassHighlight, width: 0.8),
              right: BorderSide(color: border, width: 0.5),
              bottom:BorderSide(color: border, width: 0.5),
            ),
          ),
          child: child,
        ),
      ),
    );

    content = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: shadows ?? defaultShadows,
      ),
      child: content,
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: content);
    }
    return content;
  }
}

// ─── Nebula Gradient Button ────────────────────────────────────────────────────
class NebulaButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final List<Color>? colors;
  final Color? glowColor;
  final IconData? icon;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const NebulaButton({
    super.key,
    required this.label,
    required this.onTap,
    this.colors,
    this.glowColor,
    this.icon,
    this.borderRadius = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    final gradient = colors ?? [CineColors.accentNebula, CineColors.accentIce];
    final glow = glowColor ?? gradient.first;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
              color: glow.withValues(alpha: 0.45),
              blurRadius: 20,
              spreadRadius: -2,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Section Header Widget ─────────────────────────────────────────────────────
/// Reusable section heading: accent pill/icon + gradient title + optional action
class CineSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  const CineSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    this.accentColor = CineColors.accentNebula,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
      child: Row(
        children: [
          // Icon pill
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accentColor, accentColor.withValues(alpha: 0.6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.45),
                  blurRadius: 14,
                  spreadRadius: -2,
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 12),
          // Title
          Expanded(
            child: ShaderMask(
              shaderCallback: (b) => LinearGradient(
                colors: [Colors.white, accentColor.withValues(alpha: 0.75)],
                stops: const [0.0, 1.0],
              ).createShader(b),
              child: Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
          // Optional action
          if (actionLabel != null && onAction != null)
            GestureDetector(
              onTap: onAction,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.5),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  actionLabel!,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
