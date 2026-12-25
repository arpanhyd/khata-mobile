import 'package:flutter/material.dart';

/// Material 3 Expressive + Frosted Glass color tokens for Khata.
/// Glass surfaces are reserved strictly for the top bar, bottom navigation,
/// hero summary card, and add-expense sheet. List rows stay solid and crisp.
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

ThemeData buildKhataTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final kc = isDark ? KhataColors.dark : KhataColors.light;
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
    colorScheme: colorScheme,
    scaffoldBackgroundColor: kc.canvas,
    extensions: [kc],
    splashFactory: InkSparkle.splashFactory,
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
          bodyColor: kc.ink,
          displayColor: kc.ink,
        ),
  );
}
