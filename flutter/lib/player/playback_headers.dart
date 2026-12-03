/// Request metadata is private. Reject injection without echoing names/values.
abstract final class PlaybackHeaders {
  static Map<String, String> validate(Map<String, String> headers) {
    if (headers.length > 32) throw ArgumentError('Too many playback headers.');
    for (final e in headers.entries) {
      if (!RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$").hasMatch(e.key) ||
          e.value.length > 8192 ||
          e.value.contains(RegExp(r'[\r\n\x00]')) ||
          const {
            'host',
            'content-length',
            'connection',
          }.contains(e.key.toLowerCase())) {
        throw ArgumentError('Invalid playback request headers.');
      }
    }
    return Map.unmodifiable(headers);
  }
}
