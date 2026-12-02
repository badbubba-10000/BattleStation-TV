import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;

/// A real outline painted by Material, not a second card or an overlay on content.
class GradientCardBorder extends RoundedRectangleBorder {
  const GradientCardBorder({
    required this.colors,
    super.borderRadius,
    super.side = const BorderSide(width: 1),
  });
  final List<Color> colors;
  @override
  bool operator ==(Object other) =>
      other is GradientCardBorder &&
      side == other.side &&
      borderRadius == other.borderRadius &&
      listEquals(colors, other.colors);
  @override
  int get hashCode => Object.hash(side, borderRadius, Object.hashAll(colors));
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.width <= 0 || side.style == BorderStyle.none || rect.isEmpty) {
      return;
    }
    final path = borderRadius
        .resolve(textDirection)
        .toRRect(rect)
        .deflate(side.width / 2);
    canvas.drawRRect(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side.width
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );
  }

  @override
  GradientCardBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
  }) => GradientCardBorder(
    colors: colors,
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
  );
  @override
  GradientCardBorder scale(double t) =>
      copyWith(side: side.scale(t), borderRadius: borderRadius * t);
}

class SurfaceFinish extends ThemeExtension<SurfaceFinish> {
  const SurfaceFinish({
    this.layered = false,
    this.sourceColor,
    this.renderedColor,
  });
  final bool layered;
  final Color? sourceColor, renderedColor;
  @override
  SurfaceFinish copyWith({bool? layered}) => SurfaceFinish(
    layered: layered ?? this.layered,
    sourceColor: sourceColor,
    renderedColor: renderedColor,
  );
  @override
  SurfaceFinish lerp(covariant SurfaceFinish? other, double t) =>
      t < .5 ? this : other ?? this;
}

/// Shared by settings groups and storage cards. Colors come from the active theme.
class LayeredPanel extends StatelessWidget {
  const LayeredPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context),
        base = theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    final layered = theme.extension<SurfaceFinish>()?.layered ?? false;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: layered
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      theme.colorScheme.primary.withValues(alpha: .055),
                      base,
                    ),
                    base,
                    Color.alphaBlend(
                      theme.colorScheme.secondary.withValues(alpha: .025),
                      base,
                    ),
                  ],
                )
              : null,
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
