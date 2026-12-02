import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:iptvmac/app/library_model.dart';

import 'background_model.dart';
import 'core_services.dart';

class BackgroundEntry {
  const BackgroundEntry(
    this.id,
    this.name,
    this.pattern,
    this.a,
    this.b, {
    this.artAsset,
  });
  final String id, name;
  final int pattern, a, b;

  /// Future approved artwork can be added to the catalog without changing readers.
  final String? artAsset;
}

const builtInBackgrounds = <BackgroundEntry>[
  BackgroundEntry('bstv-command-center', 'BattleStation Command Center', 0, 0xFF0B0C18, 0xFF7838D6, artAsset: 'assets/preset_backgrounds/bstv-command-center.webp'),
  BackgroundEntry('bstv-orbital-map', 'Tactical Orbital Map', 0, 0xFF0B0C18, 0xFF7838D6, artAsset: 'assets/preset_backgrounds/bstv-orbital-map.webp'),
  BackgroundEntry('bstv-neon-circuit', 'Neon Circuitboard', 0, 0xFF0B0C18, 0xFF7838D6, artAsset: 'assets/preset_backgrounds/bstv-neon-circuit.webp'),
  BackgroundEntry('bstv-deep-nebula', 'Deep Space Nebula', 0, 0xFF0B0C18, 0xFF7838D6, artAsset: 'assets/preset_backgrounds/bstv-deep-nebula.webp'),
  BackgroundEntry('bstv-aurora-waves', 'Aurora Waves', 0, 0xFF0B0C18, 0xFF7838D6, artAsset: 'assets/preset_backgrounds/bstv-aurora-waves.webp'),
  BackgroundEntry('bstv-crimson-cinema', 'Crimson Cinema', 0, 0xFF09090B, 0xFF461016, artAsset: 'assets/preset_backgrounds/bstv-crimson-cinema.webp'),
  BackgroundEntry('bstv-red-velvet', 'Red Velvet', 0, 0xFF09090B, 0xFF461016, artAsset: 'assets/preset_backgrounds/bstv-red-velvet.webp'),
  BackgroundEntry('bstv-emerald-horizon', 'Emerald Horizon', 0, 0xFF071711, 0xFF114B34, artAsset: 'assets/preset_backgrounds/bstv-emerald-horizon.webp'),
  BackgroundEntry('bstv-green-glass', 'Green Glass', 0, 0xFF071711, 0xFF114B34, artAsset: 'assets/preset_backgrounds/bstv-green-glass.webp'),
  BackgroundEntry('bstv-midnight-spectrum', 'Midnight Spectrum', 0, 0xFF090B17, 0xFF27203F, artAsset: 'assets/preset_backgrounds/bstv-midnight-spectrum.webp'),
  BackgroundEntry('bstv-prism-glow', 'Prism Glow', 0, 0xFF090B17, 0xFF27203F, artAsset: 'assets/preset_backgrounds/bstv-prism-glow.webp'),
  BackgroundEntry('bstv-violet-crystal', 'Violet Crystal', 0, 0xFF101124, 0xFF25234A, artAsset: 'assets/preset_backgrounds/bstv-violet-crystal.webp'),
  BackgroundEntry('bstv-indigo-geometry', 'Indigo Geometry', 0, 0xFF101124, 0xFF25234A, artAsset: 'assets/preset_backgrounds/bstv-indigo-geometry.webp'),
  BackgroundEntry('bstv-amber-eclipse', 'Amber Eclipse', 0, 0xFF141414, 0xFF51401D, artAsset: 'assets/preset_backgrounds/bstv-amber-eclipse.webp'),
  BackgroundEntry('bstv-golden-carbon', 'Golden Carbon', 0, 0xFF141414, 0xFF51401D, artAsset: 'assets/preset_backgrounds/bstv-golden-carbon.webp'),
  BackgroundEntry('bstv-graphite-studio', 'Graphite Studio', 0, 0xFF0F0F0F, 0xFF681117, artAsset: 'assets/preset_backgrounds/bstv-graphite-studio.webp'),
  BackgroundEntry('bstv-ruby-spotlight', 'Ruby Spotlight', 0, 0xFF0F0F0F, 0xFF681117, artAsset: 'assets/preset_backgrounds/bstv-ruby-spotlight.webp'),
  BackgroundEntry('bstv-silver-frost', 'Silver Frost', 0, 0xFF10161E, 0xFF647A91, artAsset: 'assets/preset_backgrounds/bstv-silver-frost.webp'),
  BackgroundEntry('bstv-starlight-blue', 'Starlight Blue', 0, 0xFF080F26, 0xFF2875D7, artAsset: 'assets/preset_backgrounds/bstv-starlight-blue.webp'),
  BackgroundEntry('bstv-ocean-screen', 'Ocean Screen', 0, 0xFF081721, 0xFF169AD9, artAsset: 'assets/preset_backgrounds/bstv-ocean-screen.webp'),
  BackgroundEntry('bstv-broadcast-blue', 'Broadcast Blue', 0, 0xFF111923, 0xFF186AC6, artAsset: 'assets/preset_backgrounds/bstv-broadcast-blue.webp'),
  BackgroundEntry('bstv-azure-guide', 'Azure Guide', 0, 0xFF091623, 0xFF2888C9, artAsset: 'assets/preset_backgrounds/bstv-azure-guide.webp'),
  BackgroundEntry('bstv-sapphire-panels', 'Sapphire Panels', 0, 0xFF101A2E, 0xFF4A83D9, artAsset: 'assets/preset_backgrounds/bstv-sapphire-panels.webp'),
  BackgroundEntry('bstv-cyan-media', 'Cyan Media', 0, 0xFF091B25, 0xFF2789C7, artAsset: 'assets/preset_backgrounds/bstv-cyan-media.webp'),
  BackgroundEntry('bstv-glacier-light', 'Glacier Light', 0, 0xFF0D1822, 0xFF3C91C1, artAsset: 'assets/preset_backgrounds/bstv-glacier-light.webp'),
  BackgroundEntry('bstv-teal-navigator', 'Teal Navigator', 0, 0xFF071C19, 0xFF309B7F, artAsset: 'assets/preset_backgrounds/bstv-teal-navigator.webp'),
  BackgroundEntry('bstv-violet-hub', 'Violet Hub', 0, 0xFF100E1E, 0xFF7838D6, artAsset: 'assets/preset_backgrounds/bstv-violet-hub.webp'),
  BackgroundEntry(
    'bstv-circuit',
    'Midnight circuit',
    0,
    0xFF060D18,
    0xFF007C91,
  ),
  BackgroundEntry('bstv-radar', 'BattleStation Command Radar', 2, 0xFF090D1B, 0xFF9260DE),
  BackgroundEntry('bstv-cinema', 'Cinema halo', 1, 0xFF080C19, 0xFF733D8A),
  BackgroundEntry('bstv-nebula', 'Nebula arcs', 1, 0xFF0A0C26, 0xFF244F96),
  BackgroundEntry('bstv-grid', 'Quantum grid', 0, 0xFF020D17, 0xFF165157),
  BackgroundEntry('bstv-teal', 'Teal horizon', 4, 0xFF05121C, 0xFF217B8B),
  BackgroundEntry(
    'bstv-terminal',
    'Command terminal',
    7,
    0xFF080D12,
    0xFF184E42,
  ),
  BackgroundEntry('bstv-aurora', 'Aurora bands', 4, 0xFF081127, 0xFF674693),
  BackgroundEntry('bstv-glass', 'Layered glass', 3, 0xFF0B1522, 0xFF355975),
  BackgroundEntry('bstv-peaks', 'Digital peaks', 5, 0xFF070F1C, 0xFF196478),
  BackgroundEntry('bstv-carbon', 'Carbon matrix', 7, 0xFF090C13, 0xFF454B56),
  BackgroundEntry('bstv-oled', 'OLED eclipse', 1, 0xFF000000, 0xFF172838),
  BackgroundEntry('bstv-sunset', 'Cinema sunset', 4, 0xFF130E23, 0xFF8B4438),
  BackgroundEntry('get-sonar', 'Brass sonar', 2, 0xFF050D19, 0xFFC5A453),
  BackgroundEntry('get-hull', 'Pressure hull', 3, 0xFF0A1421, 0xFF42617C),
  BackgroundEntry('get-ocean', 'Deep ocean', 4, 0xFF020C18, 0xFF216773),
  BackgroundEntry('get-command', 'Steel command', 7, 0xFF050D19, 0xFF486B86),
  BackgroundEntry('get-bearings', 'Brass bearings', 2, 0xFF0B1D30, 0xFFA88745),
  BackgroundEntry('get-passage', 'Silent passage', 5, 0xFF030C16, 0xFF204D68),
  BackgroundEntry(
    'get-workshop',
    'Seabee-inspired steel workshop',
    0,
    0xFF101B25,
    0xFF927D49,
  ),
  BackgroundEntry(
    'get-periscope',
    'Periscope light',
    1,
    0xFF050D19,
    0xFF527986,
  ),
  BackgroundEntry('get-horizon', 'Naval horizon', 5, 0xFF0A1B2A, 0xFF627A8B),
  BackgroundEntry(
    'get-contours',
    'Abyssal contours',
    4,
    0xFF020812,
    0xFF1A5260,
  ),
  BackgroundEntry('get-machinery', 'Machinery bay', 3, 0xFF121B24, 0xFF826D41),
  BackgroundEntry('get-midnight', 'Navy midnight', 7, 0xFF050D19, 0xFF233E57),
];
List<BackgroundEntry> editionBackgrounds(bool navy) => builtInBackgrounds
    .where((e) => e.id.startsWith(navy ? 'get-' : 'bstv-'))
    .toList();

class BackgroundScene extends StatelessWidget {
  const BackgroundScene({super.key, required this.style, this.load});
  final BackgroundStyle style;
  final Future<Uint8List?> Function(String)? load;
  @override
  Widget build(BuildContext context) {
    Widget content;
    final alignment = Alignment(style.number('x'), style.number('y'));
    if (style.kind == 'image') {
      content = FutureBuilder<Uint8List?>(
        future: load?.call(style.asset!),
        builder: (_, s) {
          if (s.data == null) {
            return ColoredBox(color: Color(style.color('color')));
          }
          final fit = style.values['fit'];
          return Image.memory(
            s.data!,
            gaplessPlayback: true,
            cacheWidth: 1920,
            width: double.infinity,
            height: double.infinity,
            fit: switch (fit) {
              'fit' => BoxFit.contain,
              'stretch' => BoxFit.fill,
              'center' || 'tile' => BoxFit.none,
              _ => BoxFit.cover,
            },
            alignment: fit == 'center' ? Alignment.center : alignment,
            repeat: fit == 'tile' ? ImageRepeat.repeat : ImageRepeat.noRepeat,
            errorBuilder: (_, _, _) =>
                ColoredBox(color: Color(style.color('color'))),
          );
        },
      );
    } else if (style.kind == 'builtin') {
      final entry =
          builtInBackgrounds.where((e) => e.id == style.builtin).firstOrNull ??
          builtInBackgrounds.first;
      final vector = CustomPaint(
        painter: _BackgroundPainter(entry),
        size: Size.infinite,
      );
      content = entry.artAsset == null
          ? vector
          : Image.asset(
              entry.artAsset!,
              fit: BoxFit.cover,
              cacheWidth: 1920,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => vector,
            );
    } else {
      content = DecoratedBox(
        decoration: BoxDecoration(
          color: Color(style.color('color')),
          gradient: style.kind == 'gradient'
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(style.color('color')),
                    Color(style.color('color2')),
                  ],
                )
              : null,
        ),
      );
    }
    final contrast = style.number('contrast'),
        offset = style.number('brightness') * 255 + 128 * (1 - contrast);
    content = ColorFiltered(
      colorFilter: ColorFilter.matrix([
        contrast,
        0,
        0,
        0,
        offset,
        0,
        contrast,
        0,
        0,
        offset,
        0,
        0,
        contrast,
        0,
        offset,
        0,
        0,
        0,
        1,
        0,
      ]),
      child: content,
    );
    if (style.number('blur') > 0) {
      content = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: style.number('blur'),
          sigmaY: style.number('blur'),
        ),
        child: content,
      );
    }
    return IgnorePointer(
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Opacity(opacity: style.number('opacity'), child: content),
            ColoredBox(
              color: Color(style.color('tint')).withValues(
                alpha:
                    Color(style.color('tint')).a *
                    style.number('tintIntensity'),
              ),
            ),
            ColoredBox(
              color: Colors.black.withValues(alpha: style.number('overlay')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Preserve the original theme canvas beneath scopes that do not apply here.
class BackgroundCanvasColor extends ThemeExtension<BackgroundCanvasColor> {
  const BackgroundCanvasColor(this.color);
  final Color color;
  @override
  BackgroundCanvasColor copyWith({Color? color}) =>
      BackgroundCanvasColor(color ?? this.color);
  @override
  BackgroundCanvasColor lerp(
    covariant BackgroundCanvasColor? other,
    double t,
  ) => BackgroundCanvasColor(Color.lerp(color, other?.color ?? color, t)!);
}

ThemeData transparentBackgroundCanvas(ThemeData theme) => theme.copyWith(
  scaffoldBackgroundColor: Colors.transparent,
  extensions: [
    ...theme.extensions.values,
    BackgroundCanvasColor(theme.scaffoldBackgroundColor),
  ],
);

/// Main canvas and supported section overrides use the same portable preferences.
class BackgroundCanvas extends StatelessWidget {
  const BackgroundCanvas({super.key, required this.child, this.section});
  final Widget child;
  final String? section;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    final set = model.prefs.bstvTheme.backgrounds;
    if (MediaQuery.highContrastOf(context)) return child;
    final profile = model.prefs
        .effectiveLayout(MediaQuery.sizeOf(context).shortestSide)
        .name;
    final style = section == null
        ? set.resolve(profile)
        : set.scopes['section:$section'];
    if (style == null) {
      final base = Theme.of(context).extension<BackgroundCanvasColor>();
      return section == null && base != null
          ? ColoredBox(
              key: const Key('background-unaffected-canvas'),
              color: base.color,
              child: child,
            )
          : child;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: BackgroundScene(
            style: style,
            load: context.read<CoreServices>().backgroundAssets.read,
          ),
        ),
        child,
      ],
    );
  }
}

class _BackgroundPainter extends CustomPainter {
  _BackgroundPainter(this.entry);
  final BackgroundEntry entry;
  @override
  void paint(Canvas c, Size s) {
    final a = Color(entry.a), b = Color(entry.b), r = Offset.zero & s;
    c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [a, Color.lerp(a, b, .22)!],
        ).createShader(r),
    );
    final line = Paint()
      ..color = b.withValues(alpha: .24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final seed = b.r + b.g * 3 + b.b * 7;
    final center = Offset(s.width * (.6 + seed % 3 * .06), s.height * .48);
    if (entry.pattern == 2) {
      for (var i = 1; i <= 8; i++) {
        c.drawCircle(center, s.shortestSide * i / 14, line);
      }
      c.drawLine(Offset(center.dx, 0), Offset(center.dx, s.height), line);
      c.drawLine(Offset(0, center.dy), Offset(s.width, center.dy), line);
      c.drawArc(
        Rect.fromCircle(center: center, radius: s.shortestSide * .5),
        -1.4,
        .6,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [b.withValues(alpha: .02), b.withValues(alpha: .16)],
          ).createShader(r),
      );
    } else if (entry.pattern == 3) {
      for (var i = 0; i < 7; i++) {
        final x = s.width * i / 6;
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 16, 0, 32, s.height),
            const Radius.circular(12),
          ),
          line,
        );
        for (var j = 1; j < 9; j++) {
          c.drawCircle(
            Offset(x, s.height * j / 9),
            2,
            Paint()..color = b.withValues(alpha: .4),
          );
        }
      }
    } else if (entry.pattern == 4) {
      for (var i = 0; i < 14; i++) {
        final p = Path()..moveTo(0, s.height * i / 14);
        for (var j = 0; j <= 32; j++) {
          final x = s.width * j / 32;
          p.lineTo(
            x,
            s.height * i / 14 + math.sin(j / 5 + i * .55) * s.height * .06,
          );
        }
        c.drawPath(p, line..strokeWidth = 2);
      }
    } else if (entry.pattern == 5) {
      final navy = entry.id.startsWith('get-');
      if (navy) {
        final hull = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            s.width * .18,
            s.height * .55,
            s.width * .65,
            s.height * .065,
          ),
          Radius.circular(s.height * .04),
        );
        c.drawRRect(hull, Paint()..color = b.withValues(alpha: .22));
        c.drawRect(
          Rect.fromLTWH(
            s.width * .45,
            s.height * .49,
            s.width * .07,
            s.height * .07,
          ),
          Paint()..color = b.withValues(alpha: .18),
        );
      }
      for (var i = 0; i < 8; i++) {
        final p = Path()
          ..moveTo(0, s.height * (.65 + i * .04))
          ..lineTo(s.width * .3, s.height * (.5 + i * .05))
          ..lineTo(s.width * .6, s.height * (.7 + i * .03))
          ..lineTo(s.width, s.height * (.55 + i * .04));
        c.drawPath(p, line);
      }
    } else if (entry.pattern == 1) {
      for (var i = 0; i < 5; i++) {
        c.drawCircle(
          center,
          s.shortestSide * (.18 + i * .12),
          line..strokeWidth = 4 - i * .6,
        );
      }
      c.drawRect(
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(.4, -.2),
            colors: [b.withValues(alpha: .2), a.withValues(alpha: 0)],
          ).createShader(r),
      );
    } else {
      final gap = entry.pattern == 7 ? 48.0 : 72.0;
      for (var x = 0.0; x < s.width; x += gap) {
        c.drawLine(Offset(x, 0), Offset(x, s.height), line);
      }
      for (var y = 0.0; y < s.height; y += gap) {
        c.drawLine(Offset(0, y), Offset(s.width, y), line);
      }
      for (var i = 0; i < 10; i++) {
        final x = (i * .137 + seed) % 1 * s.width,
            y = (i * .217 + seed * .3) % 1 * s.height;
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, 40 + i * 3, 12),
            const Radius.circular(3),
          ),
          Paint()..color = b.withValues(alpha: .13),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BackgroundPainter old) => old.entry != entry;
}
