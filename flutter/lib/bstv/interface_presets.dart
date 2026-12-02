// BattleStation TV original interface presets; inspired by common media layouts.
// No third-party artwork, branding, credentials or proprietary UI assets.
import 'dart:math' as math;

import 'background_model.dart';
import 'dashboard_editor_model.dart';
import 'dashboard_model.dart';
import 'theme_package.dart';
import 'interface_layout.dart';
import 'visual_design.dart';

class BstvInterfacePreset {
  const BstvInterfacePreset(
    this.name,
    this.description,
    this.accent,
    this.order, {
    this.heroHeight = 300,
    this.tileHeight = 260,
    this.list = false,
    this.padding = 12,
    this.maxItems = 8,
  });

  final String name;
  final String description;
  final int accent;
  final List<DashboardKind> order;
  final double heroHeight, tileHeight, padding;
  final int maxItems;
  final bool list;

  static const cinematic = [
    DashboardKind.featured,
    DashboardKind.movies,
    DashboardKind.series,
    DashboardKind.guide,
    DashboardKind.favorites,
    DashboardKind.downloads,
    DashboardKind.dvr,
  ];
  static const television = [
    DashboardKind.guide,
    DashboardKind.favorites,
    DashboardKind.featured,
    DashboardKind.movies,
    DashboardKind.series,
    DashboardKind.dvr,
    DashboardKind.downloads,
  ];
  static const library = [
    DashboardKind.movies,
    DashboardKind.series,
    DashboardKind.featured,
    DashboardKind.favorites,
    DashboardKind.guide,
    DashboardKind.downloads,
    DashboardKind.dvr,
  ];

  static const factoryPresetId = 'BattleStation Original';
  static BstvInterfacePreset get factoryPreset =>
      all.singleWhere((preset) => preset.name == factoryPresetId);
  bool get isFactoryDefault => name == factoryPresetId;
  String get displayName => isFactoryDefault ? 'BattleStation Cinematic' : name;

  static const all = <BstvInterfacePreset>[
    BstvInterfacePreset(
      'BattleStation Original',
      'Original BattleStation purple cinematic home dashboard',
      0xFF7838D6,
      cinematic,
    ),
    BstvInterfacePreset(
      'Netflix-inspired',
      'Netflix-inspired: full-width poster rows and a large hero',
      0xFFE53935,
      cinematic,
      heroHeight: 430,
      tileHeight: 300,
      maxItems: 12,
    ),
    BstvInterfacePreset(
      'Hulu-inspired',
      'Showcase: full-width landscape entertainment sections',
      0xFF21B66F,
      cinematic,
      heroHeight: 370,
      tileHeight: 280,
    ),
    BstvInterfacePreset(
      'Peacock-inspired',
      'Spotlight: mixed landscape movies and poster carousels',
      0xFFAD62ED,
      cinematic,
      heroHeight: 340,
      tileHeight: 240,
    ),
    BstvInterfacePreset(
      'Jellyfin-inspired',
      'Personal Library: organized poster grids, library first',
      0xFF278BCE,
      library,
      tileHeight: 300,
    ),
    BstvInterfacePreset(
      'Plex-inspired',
      'Media Center: sidebar and compact media lists',
      0xFFE6A526,
      library,
      tileHeight: 290,
    ),
    BstvInterfacePreset(
      'YouTube-inspired',
      'Content Feed: landscape thumbnails and compact hero',
      0xFFED3B38,
      library,
      heroHeight: 250,
      tileHeight: 220,
      maxItems: 16,
    ),
    BstvInterfacePreset(
      'Apple TV-inspired',
      'Spacious featured artwork',
      0xFF647A91,
      cinematic,
      heroHeight: 450,
      tileHeight: 330,
      padding: 18,
    ),
    BstvInterfacePreset(
      'Disney-inspired',
      'Blue cinema collection browsing',
      0xFF2875D7,
      cinematic,
      heroHeight: 410,
    ),
    BstvInterfacePreset(
      'Prime Video-inspired',
      'Blue highlights and widescreen content',
      0xFF169AD9,
      cinematic,
    ),
    BstvInterfacePreset(
      'Classic Cable TV',
      'Live guide at the top with list-style panels',
      0xFF186AC6,
      television,
      heroHeight: 260,
      tileHeight: 260,
      list: true,
    ),
    BstvInterfacePreset(
      'TiviMate-inspired',
      'Guide-first TV layout',
      0xFF2888C9,
      television,
      list: true,
      tileHeight: 240,
    ),
    BstvInterfacePreset(
      'IPTV Smarters-inspired',
      'Large home sections and channel lists',
      0xFF4A83D9,
      television,
      heroHeight: 330,
      list: true,
    ),
    BstvInterfacePreset(
      'Kodi-inspired',
      'Organized media-center dashboard',
      0xFF2789C7,
      library,
      list: true,
    ),
    BstvInterfacePreset(
      'Sparkle TV-inspired',
      'Guide, favorites and recording sections',
      0xFF3C91C1,
      television,
      list: true,
    ),
    BstvInterfacePreset(
      'OTT Navigator-inspired',
      'Compact lists and channel browsing',
      0xFF309B7F,
      television,
      list: true,
      tileHeight: 220,
      maxItems: 14,
    ),
    BstvInterfacePreset(
      'Streaming Hub',
      'Compact labeled navigation, featured banner and real horizontal shelves',
      BstvThemePackage.legacyAccent,
      cinematic,
      heroHeight: 220,
      tileHeight: 230,
      padding: 10,
      maxItems: 12,
    ),
  ];

  String get _navigation => switch (all.indexWhere((p) => p.name == name)) {
    0 => 'adaptive',
    1 || 2 || 7 || 8 || 9 => 'top',
    3 => 'bottom',
    4 || 5 => 'sidebar',
    6 => 'compact',
    _ => 'television',
  };

  /// Generate distinct, non-overlapping phone/tablet/desktop widget layouts.
  /// Existing user accounts, favorites, passwords and provider configurations
  /// are deliberately absent from the portable theme package.
  BstvThemePackage buildTheme() {
    final layouts = <DashboardDevice, DashboardLayout>{};
    for (final device in DashboardDevice.values) {
      final canvas = device == DashboardDevice.phone
          ? 400.0
          : device == DashboardDevice.tablet
          ? 800.0
          : 1200.0;
      final columns = device == DashboardDevice.phone ? 1 : 2;
      final standardWidth = canvas / columns;
      final widgets = <DashboardInstance>[];
      for (final kind in order) {
        final isHero = kind == DashboardKind.featured;
        final isGuide = kind == DashboardKind.guide;
        final media =
            kind == DashboardKind.movies || kind == DashboardKind.series;
        final wide =
            media &&
            const {
              'Netflix-inspired',
              'Hulu-inspired',
              'Peacock-inspired',
            }.contains(name);
        final width = (isHero || wide || (isGuide && list))
            ? canvas
            : standardWidth;
        final minHeight = DashboardRegistry.definitions[kind]!.minHeight;
        widgets.add(
          DashboardInstance(
            id: 'default-${kind.name}',
            kind: kind,
            width: width,
            height: math.max(minHeight, isHero ? heroHeight : tileHeight),
            maxItems: maxItems,
            displayStyle: list
                ? 'list'
                : media
                ? switch (name) {
                    'Netflix-inspired' => 'carousel',
                    'Hulu-inspired' || 'YouTube-inspired' => 'landscape',
                    'Peacock-inspired' =>
                      kind == DashboardKind.movies ? 'landscape' : 'carousel',
                    'Plex-inspired' => 'list',
                    _ => 'grid',
                  }
                : 'grid',
            padding: padding,
          ),
        );
      }
      layouts[device] = arrangeDashboard(
        DashboardLayout(device: device, widgets: widgets),
      );
    }
    return BstvThemePackage(
      appearance: 'dark',
      accentArgb: accent,
      dashboardOrder: [for (final kind in order) kind.name],
      hiddenWidgets: const [],
      backgrounds: const BackgroundSet().set(
        'global',
        BackgroundStyle.builtin(switch (name) {
          'BattleStation Original' => 'bstv-command-center',
          'Netflix-inspired' => 'bstv-crimson-cinema',
          'Hulu-inspired' => 'bstv-emerald-horizon',
          'Peacock-inspired' => 'bstv-midnight-spectrum',
          'Jellyfin-inspired' => 'bstv-violet-crystal',
          'Plex-inspired' => 'bstv-amber-eclipse',
          'YouTube-inspired' => 'bstv-graphite-studio',
          'Apple TV-inspired' => 'bstv-silver-frost',
          'Disney-inspired' => 'bstv-starlight-blue',
          'Prime Video-inspired' => 'bstv-ocean-screen',
          'Classic Cable TV' => 'bstv-broadcast-blue',
          'TiviMate-inspired' => 'bstv-azure-guide',
          'IPTV Smarters-inspired' => 'bstv-sapphire-panels',
          'Kodi-inspired' => 'bstv-cyan-media',
          'Sparkle TV-inspired' => 'bstv-glacier-light',
          'OTT Navigator-inspired' => 'bstv-teal-navigator',
          'Streaming Hub' => 'bstv-violet-hub',
          _ => 'bstv-command-center',
        }).copy({'overlay': .18}),
      ),
      layouts: name == 'Streaming Hub' || isFactoryDefault ? const {} : layouts,
      interface: InterfaceLayout(
        heroPresentation: heroHeight >= 370
            ? 'dual'
            : name == 'Streaming Hub'
            ? 'carousel'
            : 'single',
        design: VisualDesign(
          depth: list ? 1 : 3,
          posterRadius: list ? 8 : 18,
          controlRadius: list ? 8 : 14,
          posterWidth: maxItems >= 14 ? 104 : 124,
        ),
        navigation: name == 'Streaming Hub' ? 'compact' : _navigation,
        presentation: name == 'Streaming Hub' || isFactoryDefault
            ? 'streaming'
            : 'adaptive',
        homeRows: false,
        movies: list
            ? 'list'
            : maxItems >= 14
            ? 'grid'
            : 'carousel',
        series: list
            ? 'list'
            : heroHeight >= 370
            ? 'carousel'
            : 'grid',
        live: list ? 'list' : 'grid',
        spacing: padding,
        radius: list
            ? 4
            : heroHeight >= 370
            ? 18
            : 10,
        scale: list ? .95 : 1,
        reducedMotion: list,
      ),
    );
  }
}
