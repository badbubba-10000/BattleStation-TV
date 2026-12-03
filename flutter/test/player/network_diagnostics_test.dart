import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/player/playback_diagnostics.dart';
import 'package:iptvmac/player/playback_headers.dart';
import 'package:iptvmac/player/playback_controller.dart';

import 'fake_engine.dart';

class _Failure extends FakeEngine implements DiagnosticPlaybackEngine {
  _Failure(this.issue);
  final PlaybackIssue issue;
  @override
  PlaybackDiagnostics get diagnostics => PlaybackDiagnostics(issue: issue);
}

void main() {
  test('FFmpeg trace-only HTTP response status is safely classified', () {
    for (final line in [
      "http: header='HTTP/1.1 401 Unauthorized'",
      'http: http_code=401',
    ]) {
      final issue = PlaybackIssue.fromBackend(line);
      expect(issue.httpStatus, 401);
      expect(issue.retryable, isFalse);
    }
  });
  test('credential and path words cannot forge a backend classification', () {
    final issue = PlaybackIssue.fromBackend(
      'Failed to open https://private.invalid/tls-decoder-format-secret/stream?status=403',
      network: true,
    );
    expect(issue.kind, PlaybackFailureKind.unknown);
    expect(issue.httpStatus, isNull);
    expect(issue.retryable, isTrue);
  });
  test('HTTP statuses from FFmpeg and response lines stay curated', () {
    for (final text in [
      'HTTP error 401 Unauthorized',
      'HTTP/1.1 403 Forbidden',
      'Server returned 404 Not Found',
    ]) {
      final issue = PlaybackIssue.fromBackend(
        '$text https://private.invalid/user/password?token=secret',
      );
      expect(issue.httpStatus, isNotNull);
      expect(issue.retryable, isFalse);
      expect(issue.message, isNot(contains('private')));
      expect(issue.message, isNot(contains('secret')));
    }
    expect(
      PlaybackIssue.fromBackend('HTTP error 503 Service unavailable').retryable,
      isTrue,
    );
  });
  test(
    'native DNS TLS timeout and protocol failures have safe fixed details',
    () {
      for (final entry in {
        'Failed to resolve hostname private.invalid':
            BackendFailureDetail.dnsResolution,
        'Connection timed out at private.invalid':
            BackendFailureDetail.connectionTimeout,
        'TLS certificate verification failed for token=secret':
            BackendFailureDetail.tlsCertificate,
        'Protocol not on whitelist for private.invalid':
            BackendFailureDetail.protocolPolicy,
      }.entries) {
        final issue = PlaybackIssue.fromBackend(entry.key);
        expect(issue.detail, entry.value);
        expect(issue.message, isNot(contains('private.invalid')));
        expect(issue.message, isNot(contains('secret')));
      }
    },
  );
  test('unclassified network open gets bounded live retries only', () async {
    final issue = PlaybackIssue.fromBackend(
      'Failed to open private URL',
      network: true,
    );
    final engine = _Failure(issue);
    final core = PlaybackController(
      engine,
      tickInterval: null,
      retryDelay: const Duration(milliseconds: 1),
    );
    core.play('http://fixture.invalid/media', live: true);
    for (var i = 0; i < 4; i++) {
      engine.fail('safe failure');
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
    expect(core.retryAttempts, 3);
    expect(core.failed, isTrue);
    core.dispose();
  });
  test(
    'VOD and terminal authentication are not retried automatically',
    () async {
      for (final live in [true, false]) {
        final engine = _Failure(PlaybackIssue.fromBackend('HTTP error 401'));
        final core = PlaybackController(engine, tickInterval: null);
        core.play('http://fixture.invalid/media', live: live);
        engine.fail('safe failure');
        await Future<void>.delayed(Duration.zero);
        expect(core.retryAttempts, 0);
        expect(core.failed, isTrue);
        core.dispose();
      }
    },
  );
  test('header injection is rejected without echoing sensitive metadata', () {
    expect(PlaybackHeaders.validate({'User-Agent': 'BSTV QA'}), {
      'User-Agent': 'BSTV QA',
    });
    for (final headers in [
      {'User-Agent': 'secret\r\nInjected: token'},
      {'Host': 'private.invalid'},
    ]) {
      expect(
        () => PlaybackHeaders.validate(headers),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.toString(),
            'redacted',
            allOf(
              isNot(contains('secret')),
              isNot(contains('private.invalid')),
            ),
          ),
        ),
      );
    }
  });
}
