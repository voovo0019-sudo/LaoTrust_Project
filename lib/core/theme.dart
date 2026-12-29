// =============================================================================
// LT-10 AppTheme v3.0 - A안 클린 신뢰형 (2026-12-17 확정 규칙표 v2)
// 흰 바탕 + 강조색 하나(155EEF) + 1px 선 + 그림자 없음
// 줄 간격 1.5 이상 (라오어 위아래 기호 공간 확보)
// 기존 상수 이름(indigoBlue 등)은 사용처 0곳이나 지우지 않고 새 값으로 연결
// darkTheme는 app.dart에서 현재 light를 쓰므로 dark 본문은 v2.0 그대로 보존 (다크 테마는 예약)
// =============================================================================
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── A안 색 토큰 ───────────────────────────────────────────────
  static const Color primary         = Color(0xFF155EEF);
  static const Color primarySoft     = Color(0xFFEAF0FF);
  static const Color textPrimary     = Color(0xFF0B1220);
  static const Color textSecondary   = Color(0xFF5B6472);
  static const Color line            = Color(0xFFEAECF0);
  static const Color inputBorder     = Color(0xFF8A94A6);
  static const Color surfaceSubtle   = Color(0xFFF4F6F9);
  static const Color background      = Color(0xFFFFFFFF);
  static const Color successBg       = Color(0xFFE6F4EA);
  static const Color successText     = Color(0xFF17633A);
  static const Color danger          = Color(0xFFD92D20);
  static const Color footerBg        = Color(0xFF0B1220);

  // ── 곡률 ──────────────────────────────────────────────────────
  static const double radiusChip   = 8;
  static const double radiusButton = 12;
  static const double radiusInput  = 14;
  static const double radiusCard   = 16;
  static const double radiusTile   = 18;

  // ── 크기 · 배치 ───────────────────────────────────────────────
  static const double buttonHeight      = 48;
  static const double searchHeight      = 50;
  static const double tileHeight        = 96;
  static const double contentMaxWidth   = 1120;
  static const double mobileSidePadding = 20;

  // ── 간격 (4의 배수) ───────────────────────────────────────────
  static const double space4  = 4;
  static const double space8  = 8;
  static const double space12 = 12;
  static const double space16 = 16;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space32 = 32;

  // ── 기존 이름 보존 (새 값으로 연결) ───────────────────────────
  static const Color indigoBlue      = primary;
  static const Color indigoBlueLight = Color(0xFF4D8EFF);
  static const Color indigoBlueDark  = Color(0xFF0E47C4);
  static const Color white           = Color(0xFFFFFFFF);
  static const Color gold            = Color(0xFFFFB300);
  static const Color goldLight       = Color(0xFFFFD54F);
  static const Color backgroundLight = background;
  static const Color surfaceLight    = Color(0xFFFFFFFF);
  static const Color onSurfaceLight  = textPrimary;
  static const Color backgroundDark  = Color(0xFF121212);
  static const Color surfaceDark     = Color(0xFF1E1E1E);
  static const Color onSurfaceDark   = Color(0xFFE8E8E8);

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, primary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFFFD54F), Color(0xFFFFB300)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<BoxShadow> get cardShadow => const [];
  static List<BoxShadow> get buttonShadow => const [];

  // ── 라오어 글꼴 (기존 동작 그대로) ────────────────────────────
  static List<String> get notoSansLaoFallback {
    final f = GoogleFonts.notoSansLao().fontFamily;
    return f == null ? const [] : [f];
  }

  static TextStyle get textStyleLaoPrimary => GoogleFonts.notoSansLao();

  // ── Light Theme (A안 v2) ──────────────────────────────────────
  static ThemeData get light {
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusButton),
    );
    final inputShape = BorderRadius.circular(radiusInput);

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: primary,
        onPrimary: white,
        primaryContainer: primarySoft,
        onPrimaryContainer: textPrimary,
        secondary: primary,
        onSecondary: white,
        error: danger,
        onError: white,
        surface: background,
        onSurface: textPrimary,
        onSurfaceVariant: textSecondary,
        outline: inputBorder,
        outlineVariant: line,
        surfaceContainerHighest: surfaceSubtle,
      ),
      scaffoldBackgroundColor: background,

      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        shape: Border(bottom: BorderSide(color: line, width: 1)),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          height: 1.5,
          fontWeight: FontWeight.w700,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: white,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(64, buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: white,
          minimumSize: const Size(64, buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: line, width: 1),
          minimumSize: const Size(64, buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, buttonHeight),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(buttonHeight, buttonHeight),
        ),
      ),

      cardTheme: CardThemeData(
        elevation: 0,
        color: background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: const BorderSide(color: line, width: 1),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: inputShape,
          borderSide: const BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputShape,
          borderSide: const BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputShape,
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: inputShape,
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: inputShape,
          borderSide: const BorderSide(color: danger, width: 2),
        ),
        labelStyle: const TextStyle(color: textSecondary),
        hintStyle: const TextStyle(color: textSecondary),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: surfaceSubtle,
        selectedColor: primary,
        checkmarkColor: white,
        // 글자색을 비워 두면 폰에서 흰색으로 그려져 안 보인다. 반드시 색을 지정한다.
        labelStyle: TextStyle(
          fontSize: 13,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected) ? white : textPrimary,
          ),
        ),
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusChip),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),

      dividerTheme: const DividerThemeData(
        color: line,
        thickness: 1,
        space: 1,
      ),
    );

    final sansLao = GoogleFonts.notoSansLao().fontFamily!;
    final t = base.textTheme;
    final textTheme = t.copyWith(
      titleLarge: t.titleLarge?.copyWith(fontSize: 22, height: 1.5, fontWeight: FontWeight.w700),
      titleMedium: t.titleMedium?.copyWith(fontSize: 18, height: 1.5, fontWeight: FontWeight.w700),
      titleSmall: t.titleSmall?.copyWith(fontSize: 16, height: 1.5, fontWeight: FontWeight.w600),
      bodyLarge: t.bodyLarge?.copyWith(fontSize: 16, height: 1.5, fontWeight: FontWeight.w400),
      bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, height: 1.5, fontWeight: FontWeight.w400),
      bodySmall: t.bodySmall?.copyWith(fontSize: 12, height: 1.5, fontWeight: FontWeight.w400),
      labelLarge: t.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    ).apply(
      fontFamilyFallback: [sansLao],
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );

    return base.copyWith(textTheme: textTheme);
  }

  // ── Dark Theme (v2.0 그대로 보존 · 현재 미사용) ─────────────────
  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: indigoBlue,
        onPrimary: white,
        secondary: gold,
        onSecondary: Color(0xFF1A1A1A),
        surface: surfaceDark,
        onSurface: onSurfaceDark,
      ),
      scaffoldBackgroundColor: backgroundDark,
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundDark,
        foregroundColor: onSurfaceDark,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: onSurfaceDark,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: indigoBlue,
          foregroundColor: white,
          elevation: 4,
          shadowColor: const Color(0x663F51B5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: indigoBlue,
          side: const BorderSide(color: indigoBlue, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF2A2A2A),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF444444)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF444444)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: indigoBlue, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF2A2A2A),
        selectedColor: indigoBlue,
        labelStyle: const TextStyle(fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF333333),
        thickness: 1,
        space: 1,
      ),
    );

    final sansLao = GoogleFonts.notoSansLao().fontFamily!;
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamilyFallback: [sansLao],
      ),
    );
  }
}
