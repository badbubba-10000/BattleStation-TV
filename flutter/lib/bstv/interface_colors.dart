import 'toggle_theme.dart';
import 'visual_design.dart';

// Declarative appearance only. No file paths, identity or provider configuration.
import 'package:flutter/material.dart';

import 'interface_gradient.dart';

enum InterfaceColorRole {
  background,
  dashboardBackground,
  hero,
  playerOverlay,
  playerControls,
  guideBackground,
  guideProgramme,
  dvrBackground,
  calendar,
  surface,
  primary,
  secondary,
  text,
  secondaryText,
  disabled,
  navigation,
  selection,
  widgetBackground,
  widgetTitle,
  border,
  card,
  button,
  buttonText,
  hover,
  focus,
  dialog,
  input,
  icon,
  divider,
  progress,
  slider,
  switchColor,
  checkbox,
  notification,
  error,
}

class InterfaceColors {
  const InterfaceColors({
    this.values = const {},
    this.gradients = const {},
    this.paletteNames = const [],
    this.recent = const [],
    this.favorites = const [],
    this.palettes = const [],
  });
  final Map<String, int> values;
  final Map<String, InterfaceGradient> gradients;
  final List<String> paletteNames;
  static const gradientRoles = {
    'dashboardBackground',
    'widgetBackground',
    'hero',
  };
  final List<int> recent, favorites;
  final List<Map<String, int>> palettes;
  static bool validColor(Object? value) =>
      value is int && value >= 0 && value <= 0xffffffff;
  static Map<String, int> _map(Object? raw) {
    if (raw is! Map ||
        raw.length > InterfaceColorRole.values.length ||
        raw.entries.any(
          (e) =>
              !InterfaceColorRole.values.any((r) => r.name == e.key) ||
              !validColor(e.value),
        )) {
      throw const FormatException('Invalid interface colors');
    }
    return Map.unmodifiable(raw.cast<String, int>());
  }

  factory InterfaceColors.fromJson(Map raw) {
    if (raw.keys.any(
      (k) => !{
        'values',
        'recent',
        'favorites',
        'palettes',
        'gradients',
        'paletteNames',
      }.contains(k),
    )) {
      throw const FormatException('Unsupported color field');
    }
    List<int> list(String key) {
      final value = raw[key] ?? const <int>[];
      if (value is! List ||
          value.length > 24 ||
          value.any((c) => !validColor(c))) {
        throw const FormatException('Invalid saved colors');
      }
      return List.unmodifiable(value.cast<int>());
    }

    final palettes = raw['palettes'] ?? const [];
    if (palettes is! List || palettes.length > 12) {
      throw const FormatException('Too many palettes');
    }
    final gradients = raw['gradients'] ?? const {};
    final names = raw['paletteNames'] ?? const [];
    if (gradients is! Map ||
        gradients.length > 3 ||
        gradients.keys.any((k) => !gradientRoles.contains(k)) ||
        names is! List ||
        names.length > 12 ||
        names.any(
          (n) =>
              n is! String ||
              n.length > 40 ||
              RegExp(r'[\x00-\x1f]').hasMatch(n),
        )) {
      throw const FormatException('Invalid saved appearance');
    }
    return InterfaceColors(
      gradients: Map.unmodifiable({
        for (final e in gradients.entries)
          e.key as String: InterfaceGradient.fromJson(e.value as Map),
      }),
      paletteNames: List.unmodifiable(names.cast<String>()),
      values: _map(raw['values'] ?? {}),
      recent: list('recent'),
      favorites: list('favorites'),
      palettes: List.unmodifiable(palettes.map(_map)),
    );
  }
  Map<String, Object> toJson() => {
    'values': values,
    if (gradients.isNotEmpty)
      'gradients': {for (final e in gradients.entries) e.key: e.value.toJson()},
    if (paletteNames.isNotEmpty) 'paletteNames': paletteNames,
    'recent': recent,
    'favorites': favorites,
    'palettes': palettes,
  };
  InterfaceColors copy({
    Map<String, int>? values,
    Map<String, InterfaceGradient>? gradients,
    List<String>? paletteNames,
    List<int>? recent,
    List<int>? favorites,
    List<Map<String, int>>? palettes,
  }) => InterfaceColors(
    values: values ?? this.values,
    gradients: gradients ?? this.gradients,
    paletteNames: paletteNames ?? this.paletteNames,
    recent: recent ?? this.recent,
    favorites: favorites ?? this.favorites,
    palettes: palettes ?? this.palettes,
  );
  Color color(InterfaceColorRole role, Color fallback) =>
      values[role.name] == null ? fallback : Color(values[role.name]!);

  Color current(InterfaceColorRole role, ThemeData t) =>
      color(role, switch (role) {
        InterfaceColorRole.dvrBackground ||
        InterfaceColorRole.background ||
        InterfaceColorRole.dashboardBackground => t.scaffoldBackgroundColor,
        InterfaceColorRole.hero ||
        InterfaceColorRole.widgetBackground ||
        InterfaceColorRole.card => t.colorScheme.surfaceContainerLow,
        InterfaceColorRole.widgetTitle ||
        InterfaceColorRole.text => t.colorScheme.onSurface,
        InterfaceColorRole.secondaryText ||
        InterfaceColorRole.icon => t.colorScheme.onSurfaceVariant,
        InterfaceColorRole.disabled => t.disabledColor,
        InterfaceColorRole.navigation =>
          t.navigationRailTheme.backgroundColor ??
              t.colorScheme.surfaceContainerLow,
        InterfaceColorRole.selection => t.colorScheme.secondaryContainer,
        InterfaceColorRole.secondary => t.colorScheme.secondary,
        InterfaceColorRole.guideBackground ||
        InterfaceColorRole.surface => t.colorScheme.surface,
        InterfaceColorRole.buttonText => t.colorScheme.onPrimary,
        InterfaceColorRole.border => t.colorScheme.outlineVariant,
        InterfaceColorRole.divider => t.dividerColor,
        InterfaceColorRole.guideProgramme ||
        InterfaceColorRole.calendar ||
        InterfaceColorRole.dialog =>
          t.dialogTheme.backgroundColor ?? t.colorScheme.surfaceContainerHigh,
        InterfaceColorRole.input =>
          t.inputDecorationTheme.fillColor ??
              t.colorScheme.surfaceContainerHighest,
        InterfaceColorRole.hover => t.hoverColor,
        InterfaceColorRole.notification =>
          t.snackBarTheme.backgroundColor ?? t.colorScheme.inverseSurface,
        InterfaceColorRole.error => t.colorScheme.error,
        InterfaceColorRole.playerOverlay => const Color(0x8c000000),
        InterfaceColorRole.playerControls => Colors.white,
        _ => t.colorScheme.primary,
      });
  ThemeData apply(ThemeData theme) {
    if (values.isEmpty && gradients.isEmpty) return theme;
    final old = theme.colorScheme;
    Color c(InterfaceColorRole r, Color fallback) => color(r, fallback);
    final scheme = old.copyWith(
      primary: c(InterfaceColorRole.primary, old.primary),
      secondary: c(InterfaceColorRole.secondary, old.secondary),
      surface: c(InterfaceColorRole.surface, old.surface),
      onSurface: c(InterfaceColorRole.text, old.onSurface),
      onSurfaceVariant: c(
        InterfaceColorRole.secondaryText,
        old.onSurfaceVariant,
      ),
      outline: c(InterfaceColorRole.border, old.outline),
      outlineVariant: c(InterfaceColorRole.border, old.outlineVariant),
      error: c(InterfaceColorRole.error, old.error),
    );
    final selection = c(
      InterfaceColorRole.selection,
      scheme.secondaryContainer,
    );
    final button = c(InterfaceColorRole.button, scheme.primary);
    final buttonText = c(InterfaceColorRole.buttonText, scheme.onPrimary);
    final noticeBackground = c(InterfaceColorRole.notification, scheme.inverseSurface);
    final opaqueNotice = Color.alphaBlend(noticeBackground, scheme.surface);
    final noticeText = opaqueNotice.computeLuminance() > .179 ? Colors.black : Colors.white;
    final result = theme.copyWith(
      bannerTheme: theme.bannerTheme.copyWith(
        backgroundColor: noticeBackground,
        contentTextStyle: TextStyle(color: noticeText),
      ),
      extensions: [
        ...theme.extensions.values.where((e) => e is! InterfaceColorTheme),
        InterfaceColorTheme(this),
      ],
      datePickerTheme: theme.datePickerTheme.copyWith(
        backgroundColor: c(
          InterfaceColorRole.calendar,
          theme.datePickerTheme.backgroundColor ?? scheme.surfaceContainerHigh,
        ),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: c(
        InterfaceColorRole.background,
        theme.scaffoldBackgroundColor,
      ),
      disabledColor: c(InterfaceColorRole.disabled, theme.disabledColor),
      hoverColor: c(InterfaceColorRole.hover, theme.hoverColor),
      focusColor: c(InterfaceColorRole.focus, theme.focusColor),
      textTheme: theme.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      iconTheme: theme.iconTheme.copyWith(
        color: c(InterfaceColorRole.icon, scheme.onSurfaceVariant),
      ),
      dividerColor: c(InterfaceColorRole.divider, theme.dividerColor),
      cardTheme: theme.cardTheme.copyWith(
        color: c(
          InterfaceColorRole.card,
          theme.cardTheme.color ?? scheme.surfaceContainerLow,
        ),
      ),
      dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: c(
          InterfaceColorRole.dialog,
          scheme.surfaceContainerHigh,
        ),
      ),
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: c(
          InterfaceColorRole.input,
          theme.inputDecorationTheme.fillColor ??
              scheme.surfaceContainerHighest,
        ),
      ),
      navigationRailTheme: theme.navigationRailTheme.copyWith(
        backgroundColor: c(InterfaceColorRole.navigation, scheme.surface),
        indicatorColor: selection,
      ),
      navigationBarTheme: theme.navigationBarTheme.copyWith(
        backgroundColor: c(InterfaceColorRole.navigation, scheme.surface),
        indicatorColor: selection,
      ),
      drawerTheme: theme.drawerTheme.copyWith(
        backgroundColor: c(InterfaceColorRole.navigation, scheme.surface),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style:
            theme.filledButtonTheme.style?.copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.disabled)
                    ? theme.disabledColor
                    : button,
              ),
              foregroundColor: WidgetStatePropertyAll(buttonText),
            ) ??
            FilledButton.styleFrom(
              backgroundColor: button,
              foregroundColor: buttonText,
            ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: button,
          foregroundColor: buttonText,
        ),
      ),
      progressIndicatorTheme: theme.progressIndicatorTheme.copyWith(
        color: c(InterfaceColorRole.progress, scheme.primary),
      ),
      sliderTheme: theme.sliderTheme.copyWith(
        activeTrackColor: c(InterfaceColorRole.slider, scheme.primary),
        thumbColor: c(InterfaceColorRole.slider, scheme.primary),
      ),
      checkboxTheme: theme.checkboxTheme.copyWith(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? c(InterfaceColorRole.checkbox, scheme.primary)
              : null,
        ),
      ),
      snackBarTheme: theme.snackBarTheme.copyWith(
        backgroundColor: c(
          InterfaceColorRole.notification,
          scheme.inverseSurface,
        ),
      ),
    );
    final finished =
        theme.extension<VisualDesign>()?.finish(
          result,
          cardBase: values['card'] == null ? null : Color(values['card']!),
        ) ??
        result;
    return applyToggleTheme(
      finished,
      accent: c(InterfaceColorRole.switchColor, scheme.primary),
    );
  }
}

class InterfaceColorTheme extends ThemeExtension<InterfaceColorTheme> {
  const InterfaceColorTheme(this.colors);
  final InterfaceColors colors;
  @override
  InterfaceColorTheme copyWith({InterfaceColors? colors}) =>
      InterfaceColorTheme(colors ?? this.colors);
  @override
  InterfaceColorTheme lerp(covariant InterfaceColorTheme? other, double t) =>
      other == null || t < .5 ? this : other;
}

Color interfaceColor(
  BuildContext context,
  InterfaceColorRole role,
  Color fallback,
) => MediaQuery.highContrastOf(context)
    ? fallback
    : Theme.of(context)
              .extension<InterfaceColorTheme>()
              ?.colors
              .color(role, fallback) ??
          fallback;
