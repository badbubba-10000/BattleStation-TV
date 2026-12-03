// BattleStation TV, 2026. GPLv3; see BSTV-NOTICE.md.
enum PlaybackStage { initializing, loading, buffering, playing, failed }

enum PlaybackFailureKind {
  authentication,
  unavailable,
  connectionLimit,
  network,
  tls,
  format,
  decoding,
  rendering,
  initialization,
  unknown,
}

enum BackendFailureDetail {
  httpResponse,
  dnsResolution,
  connectionTimeout,
  connectionRefused,
  tlsCertificate,
  protocolPolicy,
  invalidMedia,
  unclassifiedOpen,
}

class PlaybackIssue {
  const PlaybackIssue(
    this.kind,
    this.message, {
    this.httpStatus,
    this.retryable = false,
    this.detail,
    this.transportCheck = false,
  });
  final PlaybackFailureKind kind;
  final String message;
  final int? httpStatus;
  final bool retryable;
  final BackendFailureDetail? detail;
  final bool transportCheck;

  /// Raw backend messages may include credentials. Retain only curated fields.
  factory PlaybackIssue.fromBackend(Object error, {bool network = false}) {
    // Credential-bearing paths must neither be retained nor influence classification.
    final text = error
        .toString()
        .replaceAll(
          RegExp(r'''[a-z][a-z0-9+.-]*://[^\s"'<>]+''', caseSensitive: false),
          '[redacted]',
        )
        .toLowerCase();
    final code = RegExp(
      r'(?:http(?: error| status)?|https?/\d(?:\.\d)?|server returned|status code|http_code)\s*[:=]?\s*([1-5]\d{2})\b',
    ).firstMatch(text)?.group(1);
    final status = code == null ? null : int.parse(code);
    if (status == 401 || status == 403) {
      return PlaybackIssue(
        PlaybackFailureKind.authentication,
        'Stream access rejected. Check account expiry, VPN requirements and provider access.',
        httpStatus: status,
        detail: BackendFailureDetail.httpResponse,
      );
    }
    if (status == 429) {
      return PlaybackIssue(
        PlaybackFailureKind.connectionLimit,
        'Provider rate or connection limit reached. Stop other sessions before retrying.',
        httpStatus: status,
        detail: BackendFailureDetail.httpResponse,
      );
    }
    if (status == 404 || status == 410) {
      return PlaybackIssue(
        PlaybackFailureKind.unavailable,
        'Stream endpoint unavailable or expired. Refresh the playlist and check the supported stream format.',
        httpStatus: status,
        detail: BackendFailureDetail.httpResponse,
      );
    }
    if (text.contains('certificate') ||
        text.contains('tls') ||
        text.contains('ssl')) {
      return PlaybackIssue(
        PlaybackFailureKind.tls,
        'TLS certificate verification or negotiation failed. Check device time and provider certificates; verification remains enabled.',
        httpStatus: status,
        detail: BackendFailureDetail.tlsCertificate,
      );
    }
    if (text.contains('decode') || text.contains('decoder')) {
      return const PlaybackIssue(
        PlaybackFailureKind.decoding,
        'Media decoding failed. Check codec support or try software decoding.',
      );
    }
    if (text.contains('render') ||
        text.contains('texture') ||
        text.contains('d3d') ||
        text.contains('opengl')) {
      return const PlaybackIssue(
        PlaybackFailureKind.rendering,
        'Video output initialization failed. Check graphics drivers and software rendering support.',
      );
    }
    if (text.contains('demux') ||
        text.contains('format') ||
        text.contains('unrecognized') ||
        text.contains('invalid data')) {
      return const PlaybackIssue(
        PlaybackFailureKind.format,
        'No supported media was found. The endpoint may return non-media data or an unsupported format.',
      );
    }
    if (text.contains('protocol') &&
        (text.contains('whitelist') || text.contains('not allowed'))) {
      return const PlaybackIssue(
        PlaybackFailureKind.format,
        'A media protocol was rejected by the playback security policy.',
        detail: BackendFailureDetail.protocolPolicy,
      );
    }
    if (text.contains('timeout') ||
        text.contains('timed out') ||
        text.contains('connection') ||
        text.contains('host lookup') ||
        text.contains('resolve') ||
        text.contains('name or service not known') ||
        text.contains('getaddrinfo') ||
        text.contains('network is unreachable') ||
        status != null) {
      return PlaybackIssue(
        PlaybackFailureKind.network,
        'Stream connection failed. Check connectivity, VPN routing and provider availability.',
        httpStatus: status,
        retryable: status == null || status >= 500,
        detail: status != null
            ? BackendFailureDetail.httpResponse
            : (text.contains('host lookup') ||
                  text.contains('resolve') ||
                  text.contains('getaddrinfo') ||
                  text.contains('name or service not known'))
            ? BackendFailureDetail.dnsResolution
            : (text.contains('timeout') || text.contains('timed out'))
            ? BackendFailureDetail.connectionTimeout
            : BackendFailureDetail.connectionRefused,
      );
    }
    return PlaybackIssue(
      PlaybackFailureKind.unknown,
      'Media backend could not load this stream. Inspect the safe diagnostics and check provider access and format.',
      retryable: network,
      detail: BackendFailureDetail.unclassifiedOpen,
    );
  }
}

class PlaybackDiagnostics {
  const PlaybackDiagnostics({
    this.stage = PlaybackStage.initializing,
    this.protocol,
    this.issue,
    this.videoCodec,
    this.audioCodec,
    this.outputReady = false,
    this.videoWidth = 0,
    this.videoHeight = 0,
  });
  final PlaybackStage stage;
  final String? protocol, videoCodec, audioCodec;
  final PlaybackIssue? issue;
  final bool outputReady;
  final int videoWidth, videoHeight;
}

abstract interface class DiagnosticPlaybackEngine {
  PlaybackDiagnostics get diagnostics;
}

/// Delayed initialization must never open a superseded channel or a disposed session.
class LatestMediaLoad {
  int generation = 0;
  bool disposed = false;
  Future<void> submit(
    Future<void> ready,
    Future<void> Function() open,
    void Function(Object) onError,
  ) async {
    final current = ++generation;
    try {
      await ready.timeout(const Duration(seconds: 20));
      if (disposed || current != generation) return;
      await open();
    } catch (error) {
      if (!disposed && current == generation) onError(error);
    }
  }

  void dispose() {
    disposed = true;
    generation++;
  }
}
