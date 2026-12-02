import 'dart:math' as math;

import 'package:flutter/material.dart';

class InterfaceGradient {
  const InterfaceGradient({
    required this.colors,
    this.radial = false,
    this.angle = 0,
    this.x = 0,
    this.y = 0,
  });
  final List<int> colors;
  final bool radial;
  final double angle, x, y;
  factory InterfaceGradient.fromJson(Map raw) {
    if (raw.keys.any(
      (k) => !{'colors', 'radial', 'angle', 'x', 'y'}.contains(k),
    )) {
      throw const FormatException('Unsupported gradient field');
    }
    final colors = raw['colors'];
    double number(String name, double min, double max) {
      final value = raw[name] ?? 0;
      if (value is! num || !value.isFinite || value < min || value > max) {
        throw const FormatException('Invalid gradient geometry');
      }
      return value.toDouble();
    }

    if (colors is! List ||
        colors.length < 2 ||
        colors.length > 8 ||
        colors.any((c) => c is! int || c < 0 || c > 0xffffffff) ||
        raw['radial'] is! bool) {
      throw const FormatException('Invalid gradient stops');
    }
    return InterfaceGradient(
      colors: List.unmodifiable(colors.cast<int>()),
      radial: raw['radial'] as bool,
      angle: number('angle', 0, 360),
      x: number('x', -1, 1),
      y: number('y', -1, 1),
    );
  }
  Map<String, Object> toJson() => {
    'colors': colors,
    'radial': radial,
    'angle': angle,
    'x': x,
    'y': y,
  };
  Gradient render() {
    final values = colors.map(Color.new).toList();
    if (radial) {
      return RadialGradient(colors: values, center: Alignment(x, y), radius: 1);
    }
    final radians = angle * math.pi / 180;
    return LinearGradient(
      colors: values,
      begin: Alignment(-math.cos(radians), -math.sin(radians)),
      end: Alignment(math.cos(radians), math.sin(radians)),
    );
  }
}
