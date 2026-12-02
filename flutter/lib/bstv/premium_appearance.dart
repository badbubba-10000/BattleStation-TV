// Pure shared appearance composition for factory defaults and previews.
import 'theme_package.dart';
import 'interface_gradient.dart';

BstvThemePackage resetFactoryAppearance(BstvThemePackage previous) {
  final factory = BstvThemePackage.defaults();
  return BstvThemePackage(
    appearance: factory.appearance,
    accentArgb: factory.accentArgb,
    dashboardOrder: previous.dashboardOrder,
    hiddenWidgets: previous.hiddenWidgets,
    layouts: previous.layouts,
    editor: previous.editor,
    interface: previous.interface.copyWith(
      design: factory.interface.design,
      radius: factory.interface.radius,
      spacing: factory.interface.spacing,
      scale: factory.interface.scale,
    ),
    colors: factory.colors,
    backgrounds: factory.backgrounds,
  );
}

BstvThemePackage developmentAppearance(
  BstvThemePackage previous, {
  required bool navy,
}) {
  final bg = navy ? 0xFF07101F : 0xFF060D18,
      panel = navy ? 0xFF14243C : 0xFF142638;
  final primary = navy ? 0xFF38BDF8 : 0xFF00D9EE,
      secondary = navy ? 0xFF4D9CEB : 0xFF079EAB;
  final values = <String, int>{
    ...previous.colors.values,
    'background': bg,
    'dashboardBackground': bg,
    'surface': panel,
    'navigation': navy ? 0xFF0B162C : 0xFF0C1929,
    'widgetBackground': panel,
    'hero': panel,
    'card': panel,
    'dialog': panel,
    'input': panel,
    'primary': primary,
    'secondary': secondary,
    'focus': 0xFF38BDF8,
    'hover': 0x2238BDF8,
    'selection': navy ? 0xFF193456 : 0xFF123B4C,
    'text': 0xFFE6F2FF,
    'secondaryText': 0xFFA4BACD,
    'widgetTitle': 0xFFE6F2FF,
    'icon': 0xFFA4BACD,
    'border': 0xFF37516A,
    'button': navy ? 0xFF186A9D : 0xFF087786,
    'buttonText': 0xFFFFFFFF,
    'slider': primary,
    'progress': primary,
    'switchColor': primary,
    'checkbox': primary,
  };
  return previous
      .withColors(
        previous.colors.copy(
          values: values,
          gradients: {
            ...previous.colors.gradients,
            'dashboardBackground': InterfaceGradient(
              colors: [bg, navy ? 0xFF0B162C : 0xFF0C1929],
            ),
            'hero': InterfaceGradient(colors: [panel, bg]),
          },
        ),
      )
      .withInterface(
        previous.interface.copyWith(
          radius: 16,
          spacing: 16,
          design: previous.interface.design.copyWith(
            gradientBorders: true,
            layeredSurfaces: true,
            borderWidth: 1,
            borderOpacity: .55,
            panelOpacity: 1,
            depth: 2,
            posterRadius: 14,
            controlRadius: 12,
          ),
        ),
      );
}
