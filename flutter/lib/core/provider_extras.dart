/// Optional facts explicitly present in provider responses. Never inferred.
abstract final class ProviderExtras {
  static String? text(Object? value) {
    if (value is! String) return null;
    final result = value.replaceAll(RegExp(r'[\x00-\x1f]'), '').trim();
    return result.isEmpty
        ? null
        : result.substring(0, result.length > 160 ? 160 : result.length);
  }

  static Map<String, String> technical(Map info) {
    final result = <String, String>{};
    final video = info['video'], audio = info['audio'];
    if (video is Map) {
      final width = int.tryParse('${video['width']}'),
          height = int.tryParse('${video['height']}');
      if (width != null &&
          height != null &&
          width > 0 &&
          height > 0 &&
          width <= 16384 &&
          height <= 16384)
        result['Resolution'] = '$width × $height';
      final codec = text(video['codec_name']);
      if (codec != null) result['Video codec'] = codec;
    }
    if (audio is Map) {
      final codec = text(audio['codec_name']);
      if (codec != null) result['Audio codec'] = codec;
      final tags = audio['tags'];
      final language = text(tags is Map ? tags['language'] : audio['language']);
      if (language != null) result['Audio language'] = language;
    }
    final subtitles = info['subtitles'];
    if (subtitles is List) {
      final languages = subtitles
          .take(32)
          .map((s) => text(s is Map ? s['language'] : s))
          .nonNulls
          .toSet();
      if (languages.isNotEmpty) result['Subtitles'] = languages.join(', ');
    }
    return result;
  }

  static Map<String, String> cachedTechnical(Object? input) {
    if (input is! Map) return {};
    return {
      for (final key in [
        'Resolution',
        'Video codec',
        'Audio codec',
        'Audio language',
        'Subtitles',
      ])
        if (text(input[key]) != null) key: text(input[key])!,
    };
  }

  static List<Map<String, dynamic>> collection(Object? input) {
    if (input is! List) return [];
    final result = <Map<String, dynamic>>[];
    for (final entry in input.take(200)) {
      if (entry is! Map || entry['title'] is! String) continue;
      final title = (entry['title'] as String).trim(), year = entry['year'];
      if (title.isEmpty ||
          title.length > 500 ||
          year != null && (year is! int || year < 1800 || year > 2200))
        continue;
      result.add({'title': title, if (year != null) 'year': year});
    }
    return result;
  }
}
