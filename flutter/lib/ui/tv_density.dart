// Shared television sizing. Never changes saved dashboard coordinates.
import 'package:flutter/material.dart';
import 'package:iptvmac/app/device.dart';
import 'package:iptvmac/bstv/interface_layout.dart';

class TvDensity extends ThemeExtension<TvDensity> {
  const TvDensity({this.factor = 1, this.focusWidth = 2, this.focusRadius = 8});
  final double factor, focusWidth, focusRadius;
  static TvDensity of(BuildContext context) =>
      Theme.of(context).extension<TvDensity>() ?? const TvDensity();
  static double scale(String name) => switch (name) {
    'extraCompact' => .85,
    'compact' => .925,
    'large' => 1.15,
    'extraLarge' => 1.3,
    _ => 1,
  };
  double get posterWidth => 116 * factor;
  double get railWidth => 92 * factor;
  @override
  TvDensity copyWith({
    double? factor,
    double? focusWidth,
    double? focusRadius,
  }) => TvDensity(
    factor: factor ?? this.factor,
    focusWidth: focusWidth ?? this.focusWidth,
    focusRadius: focusRadius ?? this.focusRadius,
  );
  @override
  TvDensity lerp(covariant TvDensity? other, double t) => other == null
      ? this
      : TvDensity(
          factor: factor + (other.factor - factor) * t,
          focusWidth: focusWidth + (other.focusWidth - focusWidth) * t,
          focusRadius: focusRadius + (other.focusRadius - focusRadius) * t,
        );
}

ThemeData tvTheme(ThemeData base, InterfaceLayout layout) {
  if (!isTelevision) return base;
  final d = TvDensity(
    factor: TvDensity.scale(layout.tvDensity),
    focusWidth: layout.focusWidth,
    focusRadius: layout.focusRadius,
  );
  return base.copyWith(
    extensions: [...base.extensions.values.where((e) => e is! TvDensity), d],
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: base.appBarTheme.copyWith(
      toolbarHeight: 44 * d.factor,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(fontSize: 21),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    listTileTheme: base.listTileTheme.copyWith(
      dense: true,
      minVerticalPadding: 4,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    chipTheme: base.chipTheme.copyWith(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
    ),
  );
}
