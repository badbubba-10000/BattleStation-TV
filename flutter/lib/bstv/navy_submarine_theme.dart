import 'theme_package.dart';
import 'background_model.dart';
import 'interface_gradient.dart';

/// Explicit opt-in GET ETV command-console composition, never a factory migration.
BstvThemePackage navySubmarineTheme(BstvThemePackage previous)=>previous.withColors(previous.colors.copy(values:{
  ...previous.colors.values,'background':0xFF050D19,'dashboardBackground':0xFF050D19,
  'navigation':0xFF0B1D30,'surface':0xFF152B40,'card':0xFF152B40,'widgetBackground':0xFF152B40,
  'dialog':0xFF152B40,'input':0xFF101D2B,'text':0xFFE8EDF4,'widgetTitle':0xFFE8EDF4,
  'secondaryText':0xFFA8BACB,'primary':0xFFC5A453,'secondary':0xFFA88745,'border':0xFF42617C,
  'focus':0xFFC5A453,'hover':0x3342617C,'selection':0xFF29465A,'button':0xFF216773,
  'buttonText':0xFFE8EDF4,'icon':0xFFC5A453,'switchColor':0xFFC5A453,
},gradients:{...previous.colors.gradients,'hero':const InterfaceGradient(colors:[0xFF152B40,0xFF050D19])}))
 .withInterface(previous.interface.copyWith(presentation:'streaming',navigation:'sidebar',navDisplay:'both',sidebarWidth:208,spacing:14,radius:5,heroPresentation:'single',design:previous.interface.design.copyWith(gradientBorders:true,layeredSurfaces:true,borderWidth:1.5,borderOpacity:.7,depth:3,posterRadius:5,controlRadius:4,posterWidth:112)))
 .withBackgrounds(previous.backgrounds.set('global',BackgroundStyle.builtin('get-sonar')));
