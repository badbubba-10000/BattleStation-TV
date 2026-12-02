import 'package:iptvmac/bstv/interface_colors.dart';
import 'package:flutter/material.dart';

/// Real navigation shortcuts; InkWell supplies keyboard/remote activation and focus.
class HomeSectionHeading extends StatelessWidget {
  const HomeSectionHeading({
    super.key,
    required this.title,
    this.onPressed,
    this.style,
  });
  final String title;
  final VoidCallback? onPressed;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    button: onPressed != null,
    child: Tooltip(
      message: title,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            title,
            style:
                style ??
                Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: interfaceColor(
                    context,
                    InterfaceColorRole.widgetTitle,
                    Theme.of(context).colorScheme.onSurface,
                  ),
                ),
          ),
        ),
      ),
    ),
  );
}

String homeSectionDestination(String title) {
  if (title.startsWith('Recently Added Movies')) return 'Movies';
  if (title.startsWith('Recently Added Series')) return 'Series';
  if (title.startsWith('Favorite')) return 'Favorites';
  if (title == 'Continue Watching') return 'Library:continue';
  if (title == 'Watchlist') return 'Library:watchlist';
  if (title == 'Watch History') return 'Library:recent-movies';
  return 'Library:discover';
}

/// Reserve artwork, two title lines, resume caption, rating and list padding.
/// Measure the actual theme fonts instead of guessing a fixed carousel height.
double mediaShelfHeight(
  BuildContext context,
  double width, {
  double aspectRatio = 2 / 3,
}) {
  final theme = Theme.of(context).textTheme;
  double lines(TextStyle? style, int count) {
    final painter = TextPainter(
      text: TextSpan(text: List.filled(count, 'Ag').join('\n'), style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width > 0 ? width : double.infinity);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  return width / aspectRatio +
      lines(theme.bodyMedium, 2) +
      lines(theme.bodySmall, 1) +
      lines(theme.labelSmall, 1) +
      44;
}
