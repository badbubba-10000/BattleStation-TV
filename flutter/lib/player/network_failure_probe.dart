import 'dart:async';
import 'dart:io';

import 'playback_diagnostics.dart';

/// Only after native HTTP(S) opening failed without a classified cause.
/// No body is downloaded or retained; this is corroborating transport evidence,
/// not a claim that libmpv failed for the same reason. Never logs its input.
Future<PlaybackIssue?> probeNetworkFailure(
  Uri uri, {
  Map<String, String> headers = const {},
  String? userAgent,
}) async {
  if (!const {'http', 'https'}.contains(uri.scheme)) return null;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  PlaybackIssue mark(PlaybackIssue issue) => PlaybackIssue(
    issue.kind,
    issue.message,
    httpStatus: issue.httpStatus,
    retryable: issue.retryable,
    detail: issue.detail,
    transportCheck: true,
  );
  Future<PlaybackIssue?> check() async {
    if (userAgent != null && userAgent.isNotEmpty) client.userAgent = userAgent;
    final request = await client.getUrl(uri);
    request.maxRedirects = 5;
    for (final h in headers.entries) {
      request.headers.set(h.key, h.value);
    }
    if (!headers.keys.any((h) => h.toLowerCase() == 'range')) {
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
    }
    final response = await request.close();
    return response.statusCode >= 400
        ? mark(PlaybackIssue.fromBackend('HTTP status ${response.statusCode}'))
        : null;
  }

  try {
    return await check().timeout(const Duration(seconds: 5));
  } on TimeoutException {
    return mark(PlaybackIssue.fromBackend('Connection timed out'));
  } on HandshakeException {
    return mark(
      PlaybackIssue.fromBackend(
        'TLS certificate verification or negotiation failed',
      ),
    );
  } on SocketException catch (error) {
    return mark(PlaybackIssue.fromBackend(error.message, network: true));
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
