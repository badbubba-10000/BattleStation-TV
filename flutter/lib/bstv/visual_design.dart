import 'package:flutter/material.dart';

import 'premium_surface.dart';

import 'package:iptvmac/app/device.dart';

/// Portable presentation only: no identity, paths, providers or user content.
class VisualDesign extends ThemeExtension<VisualDesign> {
  const VisualDesign({
    this.gradientBorders = false,
    this.layeredSurfaces = false,
    this.borderWidth = 1,
    this.borderOpacity = .45,
    this.panelOpacity = 1,
    this.depth = 2,
    this.posterRadius = 12,
    this.controlRadius = 12,
    this.posterWidth = 120,
    this.phoneDensity = 1,
    this.tabletDensity = 1,
    this.desktopDensity = 1,
  });
  final bool gradientBorders, layeredSurfaces;
  final double borderWidth, borderOpacity, panelOpacity;
  final double depth,
      posterRadius,
      controlRadius,
      posterWidth,
      phoneDensity,
      tabletDensity,
      desktopDensity;
  static VisualDesign of(BuildContext c) =>
      Theme.of(c).extension<VisualDesign>() ?? const VisualDesign();
  double density(double width) => isDesktop
      ? desktopDensity
      : width < 600
      ? phoneDensity
      : tabletDensity;
  double densityFor(
    DeviceLayoutProfile profile, {
    double televisionDensity = 1,
  }) => switch (profile) {
    DeviceLayoutProfile.phone => phoneDensity,
    DeviceLayoutProfile.tablet => tabletDensity,
    DeviceLayoutProfile.desktop => desktopDensity,
    DeviceLayoutProfile.television => televisionDensity,
  };
  Map<String, Object> toJson() => {
    if (gradientBorders) 'gradientBorders': gradientBorders,
    if (layeredSurfaces) 'layeredSurfaces': layeredSurfaces,
    if (borderWidth != 1) 'borderWidth': borderWidth,
    if (borderOpacity != .45) 'borderOpacity': borderOpacity,
    if (panelOpacity != 1) 'panelOpacity': panelOpacity,
    'depth': depth,
    'posterRadius': posterRadius,
    'controlRadius': controlRadius,
    'posterWidth': posterWidth,
    'phoneDensity': phoneDensity,
    'tabletDensity': tabletDensity,
    'desktopDensity': desktopDensity,
  };
  factory VisualDesign.fromJson(Map<String, dynamic> value) {
    const defaults = VisualDesign();
    final fallback = <String, Object>{
      ...defaults.toJson(),
      'gradientBorders': false,
      'layeredSurfaces': false,
      'borderWidth': 1.0,
      'borderOpacity': .45,
      'panelOpacity': 1.0,
    };
    if (value.keys.any((k) => !fallback.containsKey(k))) {
      throw const FormatException('Unsupported design setting');
    }
    final numbers = <String, double>{};
    for (final key in ['gradientBorders', 'layeredSurfaces']) {
      if (value[key] != null && value[key] is! bool) {
        throw const FormatException('Invalid surface option');
      }
    }
    for (final key in fallback.keys.where(
      (k) => k != 'gradientBorders' && k != 'layeredSurfaces',
    )) {
      final raw = value[key] ?? fallback[key];
      if (raw is! num || !raw.isFinite) {
        throw const FormatException('Invalid design value');
      }
      numbers[key] = raw.toDouble();
    }
    bool range(String k, double a, double b) =>
        numbers[k]! >= a && numbers[k]! <= b;
    if (!range('borderWidth', 0, 4) ||
        !range('borderOpacity', 0, 1) ||
        !range('panelOpacity', .65, 1) ||
        !range('depth', 0, 6) ||
        !range('posterRadius', 0, 28) ||
        !range('controlRadius', 0, 28) ||
        !range('posterWidth', 96, 220) ||
        !range('phoneDensity', .85, 1.3) ||
        !range('tabletDensity', .85, 1.3) ||
        !range('desktopDensity', .85, 1.3)) {
      throw const FormatException('Design value outside supported range');
    }
    return VisualDesign(
      gradientBorders: value['gradientBorders'] as bool? ?? false,
      layeredSurfaces: value['layeredSurfaces'] as bool? ?? false,
      borderWidth: numbers['borderWidth']!,
      borderOpacity: numbers['borderOpacity']!,
      panelOpacity: numbers['panelOpacity']!,
      depth: numbers['depth']!,
      posterRadius: numbers['posterRadius']!,
      controlRadius: numbers['controlRadius']!,
      posterWidth: numbers['posterWidth']!,
      phoneDensity: numbers['phoneDensity']!,
      tabletDensity: numbers['tabletDensity']!,
      desktopDensity: numbers['desktopDensity']!,
    );
  }
  @override
  VisualDesign copyWith({
    bool? gradientBorders,
    bool? layeredSurfaces,
    double? borderWidth,
    double? borderOpacity,
    double? panelOpacity,
    double? depth,
    double? posterRadius,
    double? controlRadius,
    double? posterWidth,
    double? phoneDensity,
    double? tabletDensity,
    double? desktopDensity,
  }) => VisualDesign(
    gradientBorders: gradientBorders ?? this.gradientBorders,
    layeredSurfaces: layeredSurfaces ?? this.layeredSurfaces,
    borderWidth: borderWidth ?? this.borderWidth,
    borderOpacity: borderOpacity ?? this.borderOpacity,
    panelOpacity: panelOpacity ?? this.panelOpacity,
    depth: depth ?? this.depth,
    posterRadius: posterRadius ?? this.posterRadius,
    controlRadius: controlRadius ?? this.controlRadius,
    posterWidth: posterWidth ?? this.posterWidth,
    phoneDensity: phoneDensity ?? this.phoneDensity,
    tabletDensity: tabletDensity ?? this.tabletDensity,
    desktopDensity: desktopDensity ?? this.desktopDensity,
  );
  @override
  VisualDesign lerp(covariant VisualDesign? other, double t) =>
      t < .5 ? this : other ?? this;
  ThemeData finish(ThemeData theme, {Color? cardBase}) {
    final prior = theme.extension<SurfaceFinish>();
    final current =
        theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    final source =
        cardBase ??
        (prior?.renderedColor == current ? prior?.sourceColor : null) ??
        current;
    final rendered = source.withValues(alpha: source.a * panelOpacity);
    final base = theme.cardTheme.shape;
    final radius = base is RoundedRectangleBorder
        ? base.borderRadius
        : BorderRadius.circular(12);
    final outline = gradientBorders
        ? GradientCardBorder(
            borderRadius: radius,
            side: BorderSide(width: borderWidth),
            colors: [
              theme.colorScheme.primary.withValues(alpha: borderOpacity),
              theme.colorScheme.outlineVariant.withValues(
                alpha: borderOpacity * .6,
              ),
              theme.colorScheme.secondary.withValues(alpha: borderOpacity),
            ],
          )
        : RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              width: borderWidth,
              color: theme.colorScheme.outlineVariant.withValues(
                alpha: borderOpacity,
              ),
            ),
          );
    final overlay = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.disabled)
          ? null
          : states.contains(WidgetState.pressed)
          ? theme.colorScheme.primary.withValues(alpha: .16)
          : states.contains(WidgetState.focused)
          ? theme.colorScheme.primary.withValues(alpha: .20)
          : states.contains(WidgetState.hovered)
          ? theme.colorScheme.primary.withValues(alpha: .09)
          : null,
    );
    return theme.copyWith(
      colorScheme: layeredSurfaces
          ? theme.colorScheme.copyWith(
              surfaceContainerLow: theme.colorScheme.surface,
              surfaceContainer: theme.colorScheme.surface,
              surfaceContainerHigh: Color.alphaBlend(
                theme.colorScheme.primary.withValues(alpha: .05),
                theme.colorScheme.surface,
              ),
              surfaceContainerHighest: Color.alphaBlend(
                theme.colorScheme.primary.withValues(alpha: .09),
                theme.colorScheme.surface,
              ),
            )
          : theme.colorScheme,
      extensions: [
        ...theme.extensions.values.where((e) => e is! SurfaceFinish),
        SurfaceFinish(
          layered: layeredSurfaces,
          sourceColor: source,
          renderedColor: rendered,
        ),
      ],
      cardTheme: theme.cardTheme.copyWith(shape: outline, color: rendered),
      filledButtonTheme: FilledButtonThemeData(
        style: (theme.filledButtonTheme.style ?? const ButtonStyle()).copyWith(
          overlayColor: overlay,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: (theme.outlinedButtonTheme.style ?? const ButtonStyle())
            .copyWith(overlayColor: overlay),
      ),
    );
  }

  ThemeData apply(ThemeData t, double radius) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(controlRadius),
    );
    return finish(
      t.copyWith(
        extensions: [
          ...t.extensions.values.where((v) => v is! VisualDesign),
          this,
        ],
        cardTheme: t.cardTheme.copyWith(
          elevation: depth,
          shadowColor: t.colorScheme.shadow.withValues(alpha: .18),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(
              color: t.colorScheme.outlineVariant.withValues(alpha: .5),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: t.filledButtonTheme.style?.copyWith(
            shape: WidgetStatePropertyAll(shape),
            minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: t.outlinedButtonTheme.style?.copyWith(
            shape: WidgetStatePropertyAll(shape),
            minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          ),
        ),
        dialogTheme: t.dialogTheme.copyWith(elevation: depth + 2, shape: shape),
        popupMenuTheme: t.popupMenuTheme.copyWith(
          elevation: depth + 2,
          shape: shape,
        ),
        inputDecorationTheme: t.inputDecorationTheme.copyWith(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
        ),
        bottomSheetTheme: t.bottomSheetTheme.copyWith(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(controlRadius + 4),
            ),
          ),
        ),
      ),
    );
  }
}
