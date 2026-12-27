// Copyright (c) 2026 Khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';

/// Available Material 3 Expressive + Editorial color palettes for Khata.
enum KhataThemePalette {
  emerald('Emerald', Color(0xFF0B7A6E), Color(0xFF4ADBC5)),
  obsidian('Obsidian', Color(0xFF1A1916), Color(0xFFD9C3A3)),
  saffron('Saffron', Color(0xFFC85A17), Color(0xFFF7A35C)),
  cobalt('Cobalt', Color(0xFF2B59C3), Color(0xFF7CA5FF)),
  rosewood('Rosewood', Color(0xFFB3395B), Color(0xFFF482A0)),
  forest('Forest', Color(0xFF2D7A4D), Color(0xFF6AD694));

  const KhataThemePalette(this.label, this.lightSwatch, this.darkSwatch);
  final String label;
  final Color lightSwatch;
  final Color darkSwatch;

  static KhataThemePalette fromName(String? name) {
    return KhataThemePalette.values.firstWhere(
      (e) => e.name == name,
      orElse: () => KhataThemePalette.emerald,
    );
  }
}

/// Offline 3-role typography system bundled as local TTF assets:
/// - [display]: Instrument Serif for editorial headlines & brand wordmark.
/// - [ui] / [amount]: Plus Jakarta Sans for body UI & tabular ₹ numerals.
/// - [mono]: Geist Mono for crisp uppercase labels, dates, times, and badges.
abstract final class KhataType {
  static const String displayFamily = 'InstrumentSerif';
  static const String uiFamily = 'PlusJakartaSans';
  static const String monoFamily = 'GeistMono';

  static TextStyle display({
    required double fontSize,
    required Color color,
    bool italic = false,
    double letterSpacing = -0.3,
    double height = 1.08,
  }) =>
      TextStyle(
        fontFamily: displayFamily,
        fontFamilyFallback: const [uiFamily],
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );

  static TextStyle ui({
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w600,
    double letterSpacing = 0.0,
    double? height,
  }) =>
      TextStyle(
        fontFamily: uiFamily,
        fontSize: fontSize,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
      );

  static TextStyle amount({
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w800,
    double letterSpacing = -0.8,
    double height = 1.08,
  }) =>
      TextStyle(
        fontFamily: uiFamily,
        fontSize: fontSize,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle mono({
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w600,
    double letterSpacing = 0.6,
    double? height,
  }) =>
      TextStyle(
        fontFamily: monoFamily,
        fontSize: fontSize,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        height: height,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

/// Material 3 Expressive + Frosted Glass color tokens for Khata.
/// Glass surfaces are reserved strictly for the top bar, bottom navigation,
/// hero summary card, and bottom sheets. List rows stay solid and crisp.
@immutable
class KhataColors extends ThemeExtension<KhataColors> {
  const KhataColors({
    required this.canvas,
    required this.ink,
    required this.inkMuted,
    required this.inkSubtle,
    required this.primary,
    required this.primarySoft,
    required this.primaryFg,
    required this.warm,
    required this.warmSoft,
    required this.danger,
    required this.dangerSoft,
    required this.wa,
    required this.waSoft,
    required this.surface,
    required this.surfaceTonal,
    required this.surfaceBorder,
    required this.divider,
    required this.glassBg,
    required this.glassBgStrong,
    required this.glassBorder,
    required this.glassShadow,
    required this.ringTrack,
    required this.keyBg,
    required this.scrim,
    required this.orb1,
    required this.orb2,
    required this.orb3,
    required this.orb4,
  });

  final Color canvas;
  final Color ink;
  final Color inkMuted;
  final Color inkSubtle;
  final Color primary;
  final Color primarySoft;
  final Color primaryFg;
  final Color warm;
  final Color warmSoft;
  final Color danger;
  final Color dangerSoft;
  final Color wa;
  final Color waSoft;
  final Color surface;
  final Color surfaceTonal;
  final Color surfaceBorder;
  final Color divider;
  final Color glassBg;
  final Color glassBgStrong;
  final Color glassBorder;
  final Color glassShadow;
  final Color ringTrack;
  final Color keyBg;
  final Color scrim;
  final Color orb1;
  final Color orb2;
  final Color orb3;
  final Color orb4;

  static const light = KhataColors(
    canvas: Color(0xFFF6F4EF),
    ink: Color(0xFF12211E),
    inkMuted: Color(0xFF50615D),
    inkSubtle: Color(0xFF6B7C78),
    primary: Color(0xFF0B7A6E),
    primarySoft: Color(0x1C0B7A6E),
    primaryFg: Color(0xFFF7FFFD),
    warm: Color(0xFFD96E24),
    warmSoft: Color(0x21D96E24),
    danger: Color(0xFFC93A3A),
    dangerSoft: Color(0x1FC93A3A),
    wa: Color(0xFF169C53),
    waSoft: Color(0x1F169C53),
    surface: Color(0xFFFFFFFF),
    surfaceTonal: Color(0xFFEEEBE3),
    surfaceBorder: Color(0x1112211E),
    divider: Color(0x1112211E),
    glassBg: Color(0x9EFFFFFF),
    glassBgStrong: Color(0xC9FFFFFF),
    glassBorder: Color(0xDDFFFFFF),
    glassShadow: Color(0x280F2A25),
    ringTrack: Color(0x240B7A6E),
    keyBg: Color(0xB8FFFFFF),
    scrim: Color(0x560F1C19),
    orb1: Color(0x571AB39C),
    orb2: Color(0x52F7A962),
    orb3: Color(0x4562A6D6),
    orb4: Color(0x36F0806C),
  );

  static const dark = KhataColors(
    canvas: Color(0xFF0B1110),
    ink: Color(0xFFEEF4F2),
    inkMuted: Color(0xFFA2B5B0),
    inkSubtle: Color(0xFF7F928D),
    primary: Color(0xFF4ADBC5),
    primarySoft: Color(0x244ADBC5),
    primaryFg: Color(0xFF052622),
    warm: Color(0xFFF5A358),
    warmSoft: Color(0x29F5A358),
    danger: Color(0xFFF26B6B),
    dangerSoft: Color(0x29F26B6B),
    wa: Color(0xFF3ED17C),
    waSoft: Color(0x263ED17C),
    surface: Color(0xFF151F1D),
    surfaceTonal: Color(0xFF1D2926),
    surfaceBorder: Color(0x12FFFFFF),
    divider: Color(0x12FFFFFF),
    glassBg: Color(0x9E16221F),
    glassBgStrong: Color(0xD416221F),
    glassBorder: Color(0x26FFFFFF),
    glassShadow: Color(0x88000000),
    ringTrack: Color(0x294ADBC5),
    keyBg: Color(0x14FFFFFF),
    scrim: Color(0x94000000),
    orb1: Color(0x471EAD98),
    orb2: Color(0x38D97A2E),
    orb3: Color(0x3D387AB0),
    orb4: Color(0x29C45646),
  );

  static KhataColors forPalette(
    Brightness brightness,
    KhataThemePalette palette,
  ) {
    final isDark = brightness == Brightness.dark;
    switch (palette) {
      case KhataThemePalette.emerald:
        return isDark ? dark : light;
      case KhataThemePalette.obsidian:
        return isDark
            ? dark.copyWith(
                canvas: const Color(0xFF090A0D),
                ink: const Color(0xFFF5F2EC),
                inkMuted: const Color(0xFFA8A39A),
                inkSubtle: const Color(0xFF7B766E),
                primary: const Color(0xFFD9C3A3), // Brushed champagne
                primarySoft: const Color(0x22D9C3A3),
                primaryFg: const Color(0xFF14110C),
                warm: const Color(0xFFE6A96E),
                warmSoft: const Color(0x24E6A96E),
                danger: const Color(0xFFEB736B),
                dangerSoft: const Color(0x24EB736B),
                wa: const Color(0xFF66C996),
                waSoft: const Color(0x2266C996),
                surface: const Color(0xFF12141A),
                surfaceTonal: const Color(0xFF1B1E26),
                surfaceBorder: const Color(0x18F5F2EC),
                divider: const Color(0x14F5F2EC),
                glassBg: const Color(0xB814161D),
                glassBgStrong: const Color(0xE014161D),
                glassBorder: const Color(0x24F5F2EC),
                glassShadow: const Color(0x99000000),
                ringTrack: const Color(0x26D9C3A3),
                keyBg: const Color(0x14F5F2EC),
                scrim: Color(0xA8000000),
                orb1: const Color(0x26D9C3A3),
                orb2: const Color(0x1E6C7A96),
                orb3: const Color(0x1A8C7B65),
                orb4: const Color(0x183E4657),
              )
            : light.copyWith(
                canvas: const Color(0xFFF7F5F0), // Warm Ivory
                ink: const Color(0xFF141311),
                inkMuted: const Color(0xFF5A564E),
                inkSubtle: const Color(0xFF7C776E),
                primary: const Color(0xFF1A1916), // Deep Obsidian ink accent
                primarySoft: const Color(0x141A1916),
                primaryFg: const Color(0xFFFAF8F4),
                warm: const Color(0xFFB5692A),
                warmSoft: const Color(0x1AB5692A),
                danger: const Color(0xFFB93832),
                dangerSoft: const Color(0x18B93832),
                wa: const Color(0xFF1F7A4C),
                waSoft: const Color(0x181F7A4C),
                surface: const Color(0xFFFFFFFF),
                surfaceTonal: const Color(0xFFECE8DF),
                surfaceBorder: const Color(0x14141311),
                divider: const Color(0x12141311),
                glassBg: const Color(0xB8FFFFFF),
                glassBgStrong: const Color(0xDBFFFFFF),
                glassBorder: const Color(0xE8FFFFFF),
                glassShadow: const Color(0x1F141311),
                ringTrack: const Color(0x1F1A1916),
                keyBg: const Color(0xD4FFFFFF),
                scrim: const Color(0x52141311),
                orb1: const Color(0x26D9C3A3),
                orb2: const Color(0x1FA7B4C4),
                orb3: const Color(0x1FC8B9A6),
                orb4: const Color(0x14D4A373),
              );
      case KhataThemePalette.saffron:
        return isDark
            ? dark.copyWith(
                canvas: const Color(0xFF120F0C),
                ink: const Color(0xFFF7F1EA),
                inkMuted: const Color(0xFFBBA896),
                inkSubtle: const Color(0xFF8F7E6E),
                primary: const Color(0xFFF7A35C),
                primarySoft: const Color(0x29F7A35C),
                primaryFg: const Color(0xFF2B1303),
                surface: const Color(0xFF1D1814),
                surfaceTonal: const Color(0xFF27201B),
                glassBg: const Color(0x9E211B16),
                glassBgStrong: const Color(0xD4211B16),
                ringTrack: const Color(0x29F7A35C),
                orb1: const Color(0x47F7A35C),
                orb2: const Color(0x3DE06D53),
                orb3: const Color(0x3664A8A0),
                orb4: const Color(0x2EE3B34C),
              )
            : light.copyWith(
                canvas: const Color(0xFFFAF5EE),
                ink: const Color(0xFF241911),
                inkMuted: const Color(0xFF695647),
                inkSubtle: const Color(0xFF877363),
                primary: const Color(0xFFC85A17),
                primarySoft: const Color(0x1EC85A17),
                primaryFg: const Color(0xFFFFFAF5),
                surfaceTonal: const Color(0xFFF2E8DC),
                ringTrack: const Color(0x24C85A17),
                orb1: const Color(0x54F59B56),
                orb2: const Color(0x4FE8C168),
                orb3: const Color(0x4038A89D),
                orb4: const Color(0x38E26D5A),
              );
      case KhataThemePalette.cobalt:
        return isDark
            ? dark.copyWith(
                canvas: const Color(0xFF0C1018),
                ink: const Color(0xFFEDF2FA),
                inkMuted: const Color(0xFF9EAAC2),
                inkSubtle: const Color(0xFF77849E),
                primary: const Color(0xFF7CA5FF),
                primarySoft: const Color(0x267CA5FF),
                primaryFg: const Color(0xFF08193B),
                surface: const Color(0xFF151B27),
                surfaceTonal: const Color(0xFF1E2636),
                glassBg: const Color(0x9E171E2C),
                glassBgStrong: const Color(0xD4171E2C),
                ringTrack: const Color(0x297CA5FF),
                orb1: const Color(0x475A8DEE),
                orb2: const Color(0x3B4CC9B0),
                orb3: const Color(0x38E59A54),
                orb4: const Color(0x2E7499FF),
              )
            : light.copyWith(
                canvas: const Color(0xFFF3F6FB),
                ink: const Color(0xFF121C2D),
                inkMuted: const Color(0xFF4F5D75),
                inkSubtle: const Color(0xFF6B7991),
                primary: const Color(0xFF2B59C3),
                primarySoft: const Color(0x1C2B59C3),
                primaryFg: const Color(0xFFF7FAFF),
                surfaceTonal: const Color(0xFFE6ECF6),
                ringTrack: const Color(0x242B59C3),
                orb1: const Color(0x4F5B8DEF),
                orb2: const Color(0x473CC6B2),
                orb3: const Color(0x42F4A261),
                orb4: const Color(0x366B9BFF),
              );
      case KhataThemePalette.rosewood:
        return isDark
            ? dark.copyWith(
                canvas: const Color(0xFF140D11),
                ink: const Color(0xFFF7EEF2),
                inkMuted: const Color(0xFFC0A4B0),
                inkSubtle: const Color(0xFF917682),
                primary: const Color(0xFFF482A0),
                primarySoft: const Color(0x26F482A0),
                primaryFg: const Color(0xFF330816),
                surface: const Color(0xFF20161B),
                surfaceTonal: const Color(0xFF2A1D24),
                glassBg: const Color(0x9E24191F),
                glassBgStrong: const Color(0xD424191F),
                ringTrack: const Color(0x29F482A0),
                orb1: const Color(0x47E6678A),
                orb2: const Color(0x3BF29D64),
                orb3: const Color(0x365CAEB5),
                orb4: const Color(0x2ED95B7A),
              )
            : light.copyWith(
                canvas: const Color(0xFFFAF3F5),
                ink: const Color(0xFF27131B),
                inkMuted: const Color(0xFF6B4F5A),
                inkSubtle: const Color(0xFF8A6C78),
                primary: const Color(0xFFB3395B),
                primarySoft: const Color(0x1CB3395B),
                primaryFg: const Color(0xFFFFF8FA),
                surfaceTonal: const Color(0xFFF2E4E9),
                ringTrack: const Color(0x24B3395B),
                orb1: const Color(0x52EB7596),
                orb2: const Color(0x4CF5A96E),
                orb3: const Color(0x3D62B5BD),
                orb4: const Color(0x36D96B88),
              );
      case KhataThemePalette.forest:
        return isDark
            ? dark.copyWith(
                canvas: const Color(0xFF0C120E),
                ink: const Color(0xFFEEF5EF),
                inkMuted: const Color(0xFFA2B8A6),
                inkSubtle: const Color(0xFF7A917E),
                primary: const Color(0xFF6AD694),
                primarySoft: const Color(0x246AD694),
                primaryFg: const Color(0xFF072613),
                surface: const Color(0xFF151F18),
                surfaceTonal: const Color(0xFF1D2B21),
                glassBg: const Color(0x9E17241B),
                glassBgStrong: const Color(0xD417241B),
                ringTrack: const Color(0x296AD694),
                orb1: const Color(0x474DC47B),
                orb2: const Color(0x38D4B254),
                orb3: const Color(0x384CA89C),
                orb4: const Color(0x2975C96B),
              )
            : light.copyWith(
                canvas: const Color(0xFFF4F7F2),
                ink: const Color(0xFF132216),
                inkMuted: const Color(0xFF4E6352),
                inkSubtle: const Color(0xFF6C8270),
                primary: const Color(0xFF2D7A4D),
                primarySoft: const Color(0x1C2D7A4D),
                primaryFg: const Color(0xFFF7FFF9),
                surfaceTonal: const Color(0xFFE7EFE4),
                ringTrack: const Color(0x242D7A4D),
                orb1: const Color(0x5252C27D),
                orb2: const Color(0x4AE6BE62),
                orb3: const Color(0x3F52B2A6),
                orb4: const Color(0x337EC76E),
              );
    }
  }

  @override
  KhataColors copyWith({
    Color? canvas,
    Color? ink,
    Color? inkMuted,
    Color? inkSubtle,
    Color? primary,
    Color? primarySoft,
    Color? primaryFg,
    Color? warm,
    Color? warmSoft,
    Color? danger,
    Color? dangerSoft,
    Color? wa,
    Color? waSoft,
    Color? surface,
    Color? surfaceTonal,
    Color? surfaceBorder,
    Color? divider,
    Color? glassBg,
    Color? glassBgStrong,
    Color? glassBorder,
    Color? glassShadow,
    Color? ringTrack,
    Color? keyBg,
    Color? scrim,
    Color? orb1,
    Color? orb2,
    Color? orb3,
    Color? orb4,
  }) {
    return KhataColors(
      canvas: canvas ?? this.canvas,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkSubtle: inkSubtle ?? this.inkSubtle,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      primaryFg: primaryFg ?? this.primaryFg,
      warm: warm ?? this.warm,
      warmSoft: warmSoft ?? this.warmSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      wa: wa ?? this.wa,
      waSoft: waSoft ?? this.waSoft,
      surface: surface ?? this.surface,
      surfaceTonal: surfaceTonal ?? this.surfaceTonal,
      surfaceBorder: surfaceBorder ?? this.surfaceBorder,
      divider: divider ?? this.divider,
      glassBg: glassBg ?? this.glassBg,
      glassBgStrong: glassBgStrong ?? this.glassBgStrong,
      glassBorder: glassBorder ?? this.glassBorder,
      glassShadow: glassShadow ?? this.glassShadow,
      ringTrack: ringTrack ?? this.ringTrack,
      keyBg: keyBg ?? this.keyBg,
      scrim: scrim ?? this.scrim,
      orb1: orb1 ?? this.orb1,
      orb2: orb2 ?? this.orb2,
      orb3: orb3 ?? this.orb3,
      orb4: orb4 ?? this.orb4,
    );
  }

  @override
  KhataColors lerp(ThemeExtension<KhataColors>? other, double t) {
    if (other is! KhataColors) return this;
    return KhataColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      inkSubtle: Color.lerp(inkSubtle, other.inkSubtle, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      primaryFg: Color.lerp(primaryFg, other.primaryFg, t)!,
      warm: Color.lerp(warm, other.warm, t)!,
      warmSoft: Color.lerp(warmSoft, other.warmSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      wa: Color.lerp(wa, other.wa, t)!,
      waSoft: Color.lerp(waSoft, other.waSoft, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceTonal: Color.lerp(surfaceTonal, other.surfaceTonal, t)!,
      surfaceBorder: Color.lerp(surfaceBorder, other.surfaceBorder, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      glassBg: Color.lerp(glassBg, other.glassBg, t)!,
      glassBgStrong: Color.lerp(glassBgStrong, other.glassBgStrong, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      ringTrack: Color.lerp(ringTrack, other.ringTrack, t)!,
      keyBg: Color.lerp(keyBg, other.keyBg, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      orb1: Color.lerp(orb1, other.orb1, t)!,
      orb2: Color.lerp(orb2, other.orb2, t)!,
      orb3: Color.lerp(orb3, other.orb3, t)!,
      orb4: Color.lerp(orb4, other.orb4, t)!,
    );
  }
}

extension KhataColorsX on BuildContext {
  KhataColors get khata =>
      Theme.of(this).extension<KhataColors>() ?? KhataColors.light;
}

ThemeData buildKhataTheme(
  Brightness brightness, [
  KhataThemePalette palette = KhataThemePalette.emerald,
]) {
  final kc = KhataColors.forPalette(brightness, palette);
  final colorScheme = ColorScheme.fromSeed(
    seedColor: kc.primary,
    brightness: brightness,
    primary: kc.primary,
    onPrimary: kc.primaryFg,
    surface: kc.surface,
    onSurface: kc.ink,
    error: kc.danger,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: KhataType.uiFamily,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: kc.canvas,
    extensions: [kc],
    splashFactory: InkSparkle.splashFactory,
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
          fontFamily: KhataType.uiFamily,
          bodyColor: kc.ink,
          displayColor: kc.ink,
        ),
  );
}
