/// Portable declarative backgrounds. No absolute paths or executable content.
class BackgroundStyle {
  BackgroundStyle._(Map<String, dynamic> value)
    : values = Map.unmodifiable(value);
  final Map<String, dynamic> values;
  static const defaults = <String, Object>{
    'kind': 'solid',
    'color': 0xFF060D18,
    'color2': 0xFF142638,
    'builtin': 'bstv-circuit',
    'fit': 'fill',
    'brightness': 0.0,
    'contrast': 1.0,
    'blur': 0.0,
    'opacity': 1.0,
    'tint': 0xFF000000,
    'tintIntensity': 0.0,
    'overlay': .35,
    'x': 0.0,
    'y': 0.0,
  };
  factory BackgroundStyle.fromJson(Map<String, dynamic> json) {
    if (json.keys.any((k) => !defaults.containsKey(k) && k != 'asset')) {
      throw const FormatException('Unsupported background setting');
    }
    final v = <String, dynamic>{...defaults, ...json};
    if (!{'solid', 'gradient', 'builtin', 'image'}.contains(v['kind']) ||
        !{'fill', 'fit', 'stretch', 'center', 'tile'}.contains(v['fit'])) {
      throw const FormatException('Unsupported background type or fit');
    }
    for (final k in ['color', 'color2', 'tint']) {
      if (v[k] is! int || v[k] < 0 || v[k] > 0xFFFFFFFF) {
        throw const FormatException('Invalid background color');
      }
    }
    const ranges = {
      'brightness': [-1.0, 1.0],
      'contrast': [0.0, 2.0],
      'blur': [0.0, 24.0],
      'opacity': [0.0, 1.0],
      'tintIntensity': [0.0, 1.0],
      'overlay': [0.0, .9],
      'x': [-1.0, 1.0],
      'y': [-1.0, 1.0],
    };
    for (final e in ranges.entries) {
      final raw = v[e.key];
      if (raw is! num ||
          !raw.isFinite ||
          raw < e.value[0] ||
          raw > e.value[1]) {
        throw const FormatException('Invalid background adjustment');
      }
      v[e.key] = raw.toDouble();
    }
    if (v['builtin'] is! String ||
        !RegExp(r'^(bstv|get)-[a-z0-9-]{1,60}$').hasMatch(v['builtin'])) {
      throw const FormatException('Invalid built-in background');
    }
    if (v['asset'] != null &&
        (v['asset'] is! String ||
            !RegExp(r'^[a-f0-9]{64}\.(png|jpg|webp)$').hasMatch(v['asset']))) {
      throw const FormatException('Invalid background asset reference');
    }
    if (v['kind'] == 'image' && v['asset'] == null) {
      throw const FormatException('Image asset is missing');
    }
    if (v['kind'] != 'image') v.remove('asset');
    return BackgroundStyle._(v);
  }
  factory BackgroundStyle.builtin(String id) =>
      BackgroundStyle.fromJson({'kind': 'builtin', 'builtin': id});
  BackgroundStyle copy(Map<String, dynamic> change) =>
      BackgroundStyle.fromJson({...values, ...change});
  Map<String, Object> toJson() => {
    for (final e in values.entries)
      if (e.value != null) e.key: e.value as Object,
  };
  String get kind => values['kind'];
  String get builtin => values['builtin'];
  String? get asset => values['asset'];
  double number(String k) => values[k] as double;
  int color(String k) => values[k] as int;
}

class BackgroundSet {
  const BackgroundSet([this.scopes = const {}]);
  final Map<String, BackgroundStyle> scopes;
  static const sections = [
    'home',
    'movies',
    'series',
    'library',
    'downloads',
    'settings',
    'dvr',
  ];
  static bool validScope(String value) =>
      value == 'global' ||
      RegExp(r'^device:(phone|tablet|desktop|television)$').hasMatch(value) ||
      value.startsWith('section:') && sections.contains(value.substring(8));
  factory BackgroundSet.fromJson(Map<String, dynamic> value) {
    if (value.length > 16 ||
        value.entries.any((e) => !validScope(e.key) || e.value is! Map)) {
      throw const FormatException('Unsupported background scope');
    }
    return BackgroundSet(
      Map.unmodifiable({
        for (final e in value.entries)
          e.key: BackgroundStyle.fromJson(Map<String, dynamic>.from(e.value)),
      }),
    );
  }
  BackgroundSet set(String scope, BackgroundStyle? style) {
    if (!validScope(scope)) {
      throw const FormatException('Unsupported background scope');
    }
    final next = {...scopes};
    if (style == null) {
      next.remove(scope);
    } else {
      next[scope] = style;
    }
    return BackgroundSet(Map.unmodifiable(next));
  }

  BackgroundStyle? resolve(String device, [String? section]) =>
      scopes['section:$section'] ??
      scopes['device:$device'] ??
      scopes['global'];
  Map<String, Object> toJson() => {
    for (final e in scopes.entries) e.key: e.value.toJson(),
  };
  Set<String> get assets => {
    for (final v in scopes.values)
      if (v.asset != null) v.asset!,
  };
}
