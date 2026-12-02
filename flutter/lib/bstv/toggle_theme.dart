import 'package:flutter/material.dart';

/// Shared switch rendering. Saved accent choices stay intact; the rendered track
/// is bounded so a light thumb remains visible even with very bright accents.
ThemeData applyToggleTheme(ThemeData theme, {Color? accent}) {
  final canvas = Color.alphaBlend(
    theme.scaffoldBackgroundColor,
    theme.brightness == Brightness.dark ? Colors.black : Colors.white,
  );
  final surface = Color.alphaBlend(theme.colorScheme.surface, canvas);
  final selected = Color.alphaBlend(
    accent ?? theme.colorScheme.primary,
    surface,
  );
  Color lightThumbTrack(Color color) {
    var result = color;
    // Even the muted disabled thumb must remain distinguishable.
    const mutedThumb = Color(0xFFC5CBD3);
    while (((mutedThumb.computeLuminance() + .05) /
            (result.computeLuminance() + .05)) <
        3.0) {
      result = Color.lerp(result, Colors.black, .08)!;
    }
    return result;
  }

  Color track(Set<WidgetState> states) {
    final enabled = !states.contains(WidgetState.disabled);
    if (states.contains(WidgetState.selected)) {
      return lightThumbTrack(
        enabled ? selected : Color.lerp(selected, surface, .65)!,
      );
    }
    return lightThumbTrack(
      Color.lerp(
        surface,
        theme.brightness == Brightness.dark
            ? const Color(0xFF66717E)
            : const Color(0xFF4C5664),
        enabled ? .72 : .35,
      )!,
    );
  }

  final focus = surface.computeLuminance() > .35 ? Colors.black : Colors.white;
  return theme.copyWith(
    switchTheme: theme.switchTheme.copyWith(
      trackColor: WidgetStateProperty.resolveWith(track),
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return const Color(0xFFC5CBD3);
        }
        return states.contains(WidgetState.selected)
            ? Colors.white
            : const Color(0xFFE2E6EB);
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.focused) &&
                !states.contains(WidgetState.disabled)
            ? focus
            : focus.withValues(
                alpha: states.contains(WidgetState.disabled) ? .2 : .4,
              ),
      ),
      trackOutlineWidth: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused) ? 2.5 : 1,
      ),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return Colors.transparent;
        if (states.contains(WidgetState.focused)) {
          return focus.withValues(alpha: .24);
        }
        if (states.contains(WidgetState.pressed)) {
          return focus.withValues(alpha: .18);
        }
        if (states.contains(WidgetState.hovered)) {
          return focus.withValues(alpha: .10);
        }
        return Colors.transparent;
      }),
    ),
  );
}
