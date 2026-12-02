import 'package:iptvmac/ui/tv.dart';
// Custom accent picker. GPLv3. Changes are committed only on Apply.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

int? parseAccentHex(String input, {bool allowAlpha = false}) {
  final text = input.trim().replaceFirst(RegExp(r'^#'), '');
  if (allowAlpha && RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(text)) {
    return int.parse(text, radix: 16);
  }
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(text)) return null;
  return 0xff000000 | int.parse(text, radix: 16);
}

String accentHex(int argb, {bool allowAlpha = false}) => allowAlpha
    ? '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}'
    : '#${(argb & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Future<void> copyAccent(int color, {bool allowAlpha = false}) =>
    Clipboard.setData(
      ClipboardData(text: accentHex(color, allowAlpha: allowAlpha)),
    );

Future<int?> chooseCustomAccent(
  BuildContext context,
  int initial, {
  bool allowAlpha = false,
}) => showDialog<int>(
  context: context,
  builder: (_) => _AccentDialog(initial: initial, allowAlpha: allowAlpha),
);

class _AccentDialog extends StatefulWidget {
  const _AccentDialog({required this.initial, required this.allowAlpha});
  final bool allowAlpha;
  final int initial;
  @override
  State<_AccentDialog> createState() => _AccentDialogState();
}

class _AccentDialogState extends State<_AccentDialog> {
  late HSVColor hsv = HSVColor.fromColor(Color(widget.initial));
  late final TextEditingController hex = TextEditingController(
    text: accentHex(widget.initial, allowAlpha: widget.allowAlpha),
  );
  late final List<TextEditingController> rgb = [
    for (final shift in [16, 8, 0])
      TextEditingController(text: ((widget.initial >> shift) & 255).toString()),
  ];
  bool valid = true;
  int get argb => hsv.toColor().toARGB32();

  void sync({bool updateHex = true, bool updateRgb = true}) {
    if (updateHex) hex.text = accentHex(argb, allowAlpha: widget.allowAlpha);
    if (updateRgb) {
      for (var i = 0; i < 3; i++) {
        rgb[i].text = ((argb >> (16 - i * 8)) & 255).toString();
      }
    }
  }

  void change(HSVColor next) => setState(() {
    hsv = next;
    valid = true;
    sync();
  });
  void fromHex(String text) => setState(() {
    final value = parseAccentHex(text, allowAlpha: widget.allowAlpha);
    valid = value != null;
    if (value != null) {
      hsv = HSVColor.fromColor(Color(value));
      sync(updateHex: false);
    }
  });
  void fromRgb() => setState(() {
    final values = rgb.map((c) => int.tryParse(c.text.trim())).toList();
    valid = values.every((v) => v != null && v >= 0 && v <= 255);
    if (valid) {
      hsv = HSVColor.fromColor(
        Color.fromARGB(
          (hsv.alpha * 255).round(),
          values[0]!,
          values[1]!,
          values[2]!,
        ),
      );
      sync(updateRgb: false);
    }
  });
  @override
  void dispose() {
    hex.dispose();
    for (final c in rgb) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Custom accent color'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LayoutBuilder(
              builder: (_, box) {
                final diameter = math.min(box.maxWidth, 180.0);
                void select(Offset point) {
                  final d = point - Offset(diameter / 2, diameter / 2);
                  final hue =
                      (math.atan2(d.dy, d.dx) * 180 / math.pi + 360) % 360;
                  change(
                    hsv
                        .withHue(hue)
                        .withSaturation(
                          (d.distance / (diameter / 2))
                              .clamp(0.0, 1.0)
                              .toDouble(),
                        ),
                  );
                }

                return GestureDetector(
                  onTapDown: (e) => select(e.localPosition),
                  onPanUpdate: (e) => select(e.localPosition),
                  child: CustomPaint(
                    size: Size.square(diameter),
                    painter: _Wheel(hsv),
                  ),
                );
              },
            ),
            if (widget.allowAlpha) ...[
              Text('Opacity: ${(hsv.alpha * 100).round()}%'),
              Slider(
                value: hsv.alpha,
                onChanged: (v) => change(hsv.withAlpha(v)),
              ),
            ],
            const Text('Hue'),
            Slider(
              value: hsv.hue,
              max: 360,
              onChanged: (v) => change(hsv.withHue(v)),
            ),
            const Text('Saturation'),
            Slider(
              value: hsv.saturation,
              onChanged: (v) => change(hsv.withSaturation(v)),
            ),
            const Text('Brightness'),
            Slider(
              value: hsv.value,
              onChanged: (v) => change(hsv.withValue(v)),
            ),
            Row(
              children: [
                Expanded(
                  child: TvEditable(
                    builder: (_, node, readOnly, done) => TextField(
                      focusNode: node,
                      readOnly: readOnly,
                      onSubmitted: (_) => done(),
                      controller: hex,
                      onChanged: fromHex,
                      decoration: InputDecoration(
                        labelText: widget.allowAlpha
                            ? 'HEX (AARRGGBB or RRGGBB)'
                            : 'HEX (RRGGBB)',
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy HEX',
                  onPressed: valid
                      ? () => Clipboard.setData(
                          ClipboardData(
                            text: accentHex(
                              argb,
                              allowAlpha: widget.allowAlpha,
                            ),
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.copy),
                ),
              ],
            ),
            TextButton.icon(
              icon: const Icon(Icons.paste),
              label: const Text('Paste color'),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (mounted && data?.text != null) {
                  hex.text = data!.text!;
                  fromHex(data.text!);
                }
              },
            ),
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: TvEditable(
                        builder: (_, node, readOnly, done) => TextField(
                          focusNode: node,
                          readOnly: readOnly,
                          onSubmitted: (_) => done(),
                          controller: rgb[i],
                          keyboardType: TextInputType.number,
                          onChanged: (_) => fromRgb(),
                          decoration: InputDecoration(
                            labelText: ['Red', 'Green', 'Blue'][i],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (!valid)
              Text(
                'Enter six HEX digits or RGB values from 0 to 255.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final entry in [
                  ('Current', Color(widget.initial)),
                  ('Preview', hsv.toColor()),
                ])
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      color: entry.$2,
                      child: Text(
                        entry.$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: entry.$2.computeLuminance() > .179
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => change(HSVColor.fromColor(Color(widget.initial))),
        child: const Text('Reset'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: valid ? () => Navigator.pop(context, argb) : null,
        child: const Text('Apply'),
      ),
    ],
  );
}

class _Wheel extends CustomPainter {
  const _Wheel(this.hsv);
  final HSVColor hsv;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Colors.red,
            Color(0xffffff00),
            Color(0xff00ff00),
            Color(0xff00ffff),
            Color(0xff0000ff),
            Color(0xffff00ff),
            Colors.red,
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Color(0x00ffffff)],
        ).createShader(rect),
    );
    final angle = hsv.hue * math.pi / 180;
    final marker =
        center +
        Offset(math.cos(angle), math.sin(angle)) * (hsv.saturation * radius);
    canvas.drawCircle(
      marker,
      6,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(
      marker,
      6,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _Wheel oldDelegate) => oldDelegate.hsv != hsv;
}
