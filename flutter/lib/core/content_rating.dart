/// A score supplied in authorized IPTV metadata, with its original scale intact.
/// This does not assert a direct connection to the named external rating service.
class ContentRating {
  const ContentRating(
    this.provider,
    this.value,
    this.scale, {
    this.kind = 'general',
  });
  final String provider, kind;
  final double value, scale;
  static const providers = {
    'IPTV provider',
    'TMDb',
    'IMDb',
    'Rotten Tomatoes',
    'Metacritic',
    'Trakt',
  };
  static const kinds = {'general', 'critic', 'audience'};
  bool get valid =>
      providers.contains(provider) &&
      kinds.contains(kind) &&
      value.isFinite &&
      scale.isFinite &&
      scale > 0 &&
      scale <= 100 &&
      value > 0 &&
      value <= scale;
  double get normalized => value / scale * 10;
  String get label => '$provider${kind == 'general' ? '' : ' · $kind'}';
  String get display =>
      '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)} / ${scale.toInt()}';
  Map<String, dynamic> toJson() => {
    'provider': provider,
    'value': value,
    'scale': scale,
    'kind': kind,
  };
  static ContentRating? fromJson(Object? raw) {
    if (raw is! Map ||
        raw['provider'] is! String ||
        raw['value'] is! num ||
        raw['scale'] is! num ||
        raw['kind'] != null && raw['kind'] is! String)
      return null;
    final result = ContentRating(
      raw['provider'] as String,
      (raw['value'] as num).toDouble(),
      (raw['scale'] as num).toDouble(),
      kind: raw['kind'] as String? ?? 'general',
    );
    return result.valid ? result : null;
  }

  static List<ContentRating> fromProvider(Map data) {
    final result = <String, ContentRating>{};
    void add(ContentRating? rating) {
      if (rating != null && rating.valid)
        result['${rating.provider}:${rating.kind}'] = rating;
    }

    final declared = data['ratings'];
    if (declared is List) {
      for (final raw in declared.take(32)) {
        add(fromJson(raw));
      }
    }
    // Scores are used only when explicitly supplied; no scraping or inference.
    const keys = <String, (String, double, String)>{
      'rating_imdb': ('IMDb', 10, 'general'),
      'rating_tmdb': ('TMDb', 10, 'general'),
      'rotten_tomatoes_critic': ('Rotten Tomatoes', 100, 'critic'),
      'rotten_tomatoes_audience': ('Rotten Tomatoes', 100, 'audience'),
      'rating_metacritic': ('Metacritic', 100, 'critic'),
      'rating_trakt': ('Trakt', 100, 'audience'),
    };
    for (final e in keys.entries) {
      final value = double.tryParse('${data[e.key] ?? ''}');
      if (value != null)
        add(ContentRating(e.value.$1, value, e.value.$2, kind: e.value.$3));
    }
    return result.values.toList();
  }
}
