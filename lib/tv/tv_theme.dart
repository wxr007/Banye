import 'package:flutter/material.dart';

/// 电视端配色，参考 KazumiTV（Apple TV 移植版）的深色主题。
class TvColors {
  TvColors._();

  static const Color background = Color(0xFF0B100C);
  static const Color surface = Color(0xFF101710);
  static const Color surfaceContainer = Color(0xFF171E17);
  static const Color surfaceContainerLow = Color(0xFF111811);
  static const Color primary = Color(0xFF4CAF50);
  static const Color primaryContainer = Color(0xFF1B4F22);
  static const Color onPrimaryContainer = Color(0xFFD7F7D5);
  static const Color text = Color(0xFFE8ECE6);
  static const Color textSecondary = Color(0xFFB9C3B6);
  static const Color cardBackground = Color(0xFF151C15);
  static const Color focusFill = Color(0x1AFFFFFF);
  static const Color focusGlow = Color(0x2EFFFFFF);
}

/// 以 720 逻辑高度为基准的整体缩放，兼容 720p/1080p/4K 电视的不同密度。
class TvMetrics {
  const TvMetrics(this.scale);

  final double scale;

  factory TvMetrics.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final double raw = size.height > 0 ? size.height / 720.0 : 1.0;
    return TvMetrics(raw.clamp(0.7, 2.4).toDouble());
  }

  double sp(double value) => value * scale;
}

ThemeData buildTvTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  final scheme = const ColorScheme.dark(
    primary: TvColors.primary,
    onPrimary: Colors.white,
    primaryContainer: TvColors.primaryContainer,
    onPrimaryContainer: TvColors.onPrimaryContainer,
    secondary: TvColors.primary,
    surface: TvColors.surface,
    onSurface: TvColors.text,
    onSurfaceVariant: TvColors.textSecondary,
    outline: TvColors.textSecondary,
    error: Color(0xFFFF8A80),
  );
  return base.copyWith(
    scaffoldBackgroundColor: TvColors.background,
    canvasColor: TvColors.background,
    colorScheme: scheme,
    textTheme: base.textTheme.apply(
      bodyColor: TvColors.text,
      displayColor: TvColors.text,
    ),
    iconTheme: const IconThemeData(color: TvColors.text),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}