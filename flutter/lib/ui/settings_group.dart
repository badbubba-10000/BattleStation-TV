import 'package:flutter/material.dart';
import 'package:iptvmac/bstv/premium_surface.dart';

/// Consistent field clearance and responsive settings groups. Uses the
/// workspace width, not the full display width, and respects text scaling.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.title,
    required this.children,
    this.spacing = 16,
  });
  final String title;
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gap = spacing.clamp(12.0, 24.0).toDouble();
    return LayeredPanel(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.titleMedium),
            ),
            SizedBox(height: gap),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class SettingsGroupGrid extends StatelessWidget {
  const SettingsGroupGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
      final wide =
          constraints.hasBoundedWidth && constraints.maxWidth >= 900 * scale;
      const gap = 16.0;
      final width = wide
          ? (constraints.maxWidth - gap) / 2
          : constraints.maxWidth;
      return FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        ),
      );
    },
  );
}
