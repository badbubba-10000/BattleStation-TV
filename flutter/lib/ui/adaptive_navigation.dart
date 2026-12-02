import 'dart:math' as math;
import 'package:flutter/material.dart';

// Measure the actual accessible font; never reduce its scale to fit a rail.
double navigationLabelWidth(BuildContext context, String label, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

double responsiveRailWidth(BuildContext context, double available,
    double preferred, Iterable<String> labels, TextStyle? style) {
  final longest = labels.fold<double>(0, (w, label) =>
      math.max(w, navigationLabelWidth(context, label, style)));
  final cap = math.max(64.0, available * .35);
  return math.min(cap, math.max(preferred, longest + 32));
}

class AdaptiveNavigationContent extends StatelessWidget {
  const AdaptiveNavigationContent({super.key, required this.label,
    required this.icon, this.horizontal = false, this.display = 'both',
    this.style, this.iconSize = 24});
  final String label, display;
  final IconData icon;
  final bool horizontal;
  final TextStyle? style;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final textStyle = style ?? DefaultTextStyle.of(context).style;
    return LayoutBuilder(builder: (context, bounds) {
      final fits = navigationLabelWidth(context, label, textStyle) + 2 <= bounds.maxWidth;
      final showText = display != 'icons' && fits;
      final showIcon = display != 'text' || !fits;
      final sideBySide = horizontal && showText && showIcon &&
          navigationLabelWidth(context, label, textStyle) + iconSize + 14 <= bounds.maxWidth;
      final glyph = Icon(icon, size: iconSize);
      final text = Text(label, style: textStyle, maxLines: 1,
          softWrap: false, textAlign: TextAlign.center);
      return Semantics(label: label, child: ExcludeSemantics(child:
        sideBySide ? Row(children: [glyph, const SizedBox(width: 12), Expanded(child: text)]) :
        Column(mainAxisSize: MainAxisSize.min, children: [
          if (showIcon) glyph,
          if (showText && showIcon) const SizedBox(height: 4),
          if (showText) text,
        ]),
      ));
    });
  }
}
