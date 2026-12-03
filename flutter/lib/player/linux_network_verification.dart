import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../core/xtream_urls.dart';
import 'media_kit_engine.dart';
import 'play_request.dart';
import 'playback_diagnostics.dart';
import 'player_model.dart';
import 'player_prefs.dart';
import 'player_system.dart';

/// Installed-app integration tests; all credentials below are synthetic fixtures.
Future<void> verifyLinuxNetwork(
  String directory,
  void Function(Widget) show,
  PlayerHost Function() hostFactory,
) async {
  final counts = <String, int>{};
  const username = 'qa u+/%&ü';
  const password = 'qa p/?#%+&';
  late HttpServer https;
  Future<void> serve(HttpRequest r, File file) async {
    final size = await file.length();
    var start = 0, end = size - 1;
    final range = RegExp(r'^bytes=(\d+)-(\d*)$')
        .firstMatch(r.headers.value('range') ?? '');
    if (range != null) {
      start = int.parse(range[1]!);
      if (range[2]!.isNotEmpty)
        end = int.parse(range[2]!).clamp(start, size - 1).toInt();
      if (start >= size) {
        r.response.statusCode = 416;
        await r.response.close();
        return;
      }
      r.response.statusCode = 206;
      r.response.headers.set('Content-Range', 'bytes $start-$end/$size');
    }
    r.response.headers.set('Accept-Ranges', 'bytes');
    r.response.headers.contentType = ContentType(
      'video',
      file.path.endsWith('.ts')
          ? 'mp2t'
          : file.path.endsWith('.mkv')
          ? 'x-matroska'
          : 'mp4',
    );
    r.response.contentLength = end - start + 1;
    await r.response.addStream(file.openRead(start, end + 1));
    await r.response.close();
  }

  Future<void> handle(HttpRequest r) async {
    final path = r.uri.path;
    counts[path] = (counts[path] ?? 0) + 1;
    try {
      if (path == '/timeout') {
        await Future<void>.delayed(const Duration(seconds: 22));
        await r.response.close();
        return;
      }
      final status = RegExp(r'^/status/(401|403|404|503)$').firstMatch(path);
      if (status != null || (path == '/flaky' && counts[path] == 1)) {
        r.response.statusCode = status == null ? 503 : int.parse(status[1]!);
        await r.response.close();
        return;
      }
      if (path == '/redirect' || path == '/redirect-tls') {
        r.response.statusCode = 302;
        r.response.headers.set(
          'Location',
          path == '/redirect'
              ? '/file.mp4'
              : 'https://localhost:${https.port}/file.mp4',
        );
        await r.response.close();
        return;
      }
      if (path == '/headers' &&
          (r.headers.value('user-agent') != 'BSTV-Synthetic-QA/1.0' ||
              r.headers.value('referer') !=
                  'https://example.invalid/fixture')) {
        r.response.statusCode = 403;
        await r.response.close();
        return;
      }
      if (path.startsWith('/provider/')) {
        final parts = r.uri.pathSegments;
        if (parts.length != 5 || parts[2] != username || parts[3] != password) {
          r.response.statusCode = 403;
          await r.response.close();
          return;
        }
        await serve(
          r,
          File(
            '$directory/fixture.${parts[1] == 'live'
                ? 'ts'
                : parts[1] == 'series'
                ? 'mkv'
                : 'mp4'}',
          ),
        );
        return;
      }
      if (path.startsWith('/hls/')) {
        final leaf = r.uri.pathSegments.last;
        if (!RegExp(r'^(index\.m3u8|segment\d+\.ts)$').hasMatch(leaf)) {
          r.response.statusCode = 404;
          await r.response.close();
          return;
        }
        if (leaf.endsWith('.m3u8')) {
          r.response.headers.contentType = ContentType(
            'application',
            'vnd.apple.mpegurl',
          );
          await r.response.addStream(File('$directory/hls/$leaf').openRead());
          await r.response.close();
        } else {
          await serve(r, File('$directory/hls/$leaf'));
        }
        return;
      }
      if (path == '/interrupt' && counts[path] == 1) {
        final file = File('$directory/fixture.ts');
        r.response.contentLength = await file.length();
        await r.response.addStream(file.openRead(0, 20000));
        final socket = await r.response.detachSocket();
        socket.destroy();
        return;
      }
      await serve(
        r,
        File(
          '$directory/fixture.${path.endsWith('.mkv')
              ? 'mkv'
              : path.endsWith('.ts') || path == '/flaky' || path == '/interrupt'
              ? 'ts'
              : 'mp4'}',
        ),
      );
    } catch (_) {
      try {
        await r.response.close();
      } catch (_) {}
    }
  }

  SecurityContext context(String cert, String key) => SecurityContext()
    ..useCertificateChain('$directory/$cert')
    ..usePrivateKey('$directory/$key');
  final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  https = await HttpServer.bindSecure(
    InternetAddress.loopbackIPv4,
    0,
    context('server.crt', 'server.key'),
  );
  final badTls = await HttpServer.bindSecure(
    InternetAddress.loopbackIPv4,
    0,
    context('bad.crt', 'bad.key'),
  );
  for (final server in [http, https, badTls]) {
    server.listen((r) {
      unawaited(handle(r));
    }, onError: (Object _) {});
  }
  final base = 'http://127.0.0.1:${http.port}';
  final secure = 'https://localhost:${https.port}';
  final xtream = XtreamURLs.parse(
    server: '$base/provider',
    username: username,
    password: password,
  )!;
  Future<void> wait(
    bool Function() ready,
    String name,
    MediaKitEngine engine,
  ) async {
    final until = DateTime.now().add(const Duration(seconds: 32));
    while (!ready()) {
      if (DateTime.now().isAfter(until)) {
        throw StateError(
          'Network fixture $name timed out; status=${engine.diagnostics.issue?.httpStatus} '
          'reason=${engine.diagnostics.issue?.detail?.name} position=${engine.position}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }

  Future<void> play(
    String name,
    Uri url, {
    bool live = false,
    Map<String, String> headers = const {},
    int? expectedStatus,
    BackendFailureDetail? expectedDetail,
    bool exhaust = false,
  }) async {
    final engine = MediaKitEngine();
    show(engine.buildVideo(BoxFit.contain));
    final model = PlayerModel(
      host: hostFactory(),
      request: PlayRequest(
        title: name,
        url: url,
        isLive: live,
        httpHeaders: headers,
      ),
      engine: engine,
      system: PlayerSystem(),
      prefs: PlayerPrefs(),
    );
    var maxRetries = 0;
    final polling = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (model.core.retryAttempts > maxRetries)
        maxRetries = model.core.retryAttempts;
    });
    try {
      if (expectedStatus != null || expectedDetail != null) {
        await wait(() => model.core.failed, name, engine);
        final issue = engine.diagnostics.issue;
        if (expectedStatus != null && issue?.httpStatus != expectedStatus)
          throw StateError(
            '$name wrong HTTP status: status=${issue?.httpStatus} reason=${issue?.detail?.name} retries=${model.core.retryAttempts}',
          );
        if (expectedDetail != null && issue?.detail != expectedDetail)
          throw StateError('$name wrong safe classification: ${issue?.detail}');
        if (exhaust
            ? model.core.retryAttempts != 3
            : model.core.retryAttempts != 0)
          throw StateError('$name incorrect retry budget');
        stdout.writeln(
          'NATIVE_NETWORK_PASS $name status=${issue?.httpStatus} reason=${issue?.detail?.name} retries=${model.core.retryAttempts}',
        );
      } else {
        await wait(
          () =>
              engine.position > 0.7 &&
              engine.videoWidth > 1 &&
              engine.videoHeight > 1 &&
              engine.diagnostics.audioCodec != null &&
              engine.diagnostics.videoCodec != null,
          name,
          engine,
        );
        await engine.firstFrameRendered.timeout(const Duration(seconds: 12));
        if (name == 'interruption' && (counts['/interrupt'] ?? 0) < 2)
          throw StateError('Interruption did not reopen transport');
        stdout.writeln(
          'NATIVE_NETWORK_PASS $name frames=rendered audio=${engine.diagnostics.audioCodec} '
          'position=${engine.position.toStringAsFixed(2)} retriesObserved=$maxRetries',
        );
      }
    } finally {
      polling.cancel();
      model.dispose();
      show(const SizedBox());
      await engine.disposeAndWait().timeout(const Duration(seconds: 25));
    }
  }

  try {
    for (final ext in ['mp4', 'mkv', 'ts']) {
      await play('http-$ext', Uri.parse('$base/file.$ext'));
    }
    await play('http-hls', Uri.parse('$base/hls/index.m3u8'), live: true);
    await play('https-mp4', Uri.parse('$secure/file.mp4'));
    await play('https-hls', Uri.parse('$secure/hls/index.m3u8'), live: true);
    await play('redirect-http', Uri.parse('$base/redirect'));
    await play('redirect-https', Uri.parse('$base/redirect-tls'));
    await play(
      'request-headers',
      Uri.parse('$base/headers'),
      headers: const {
        'User-Agent': 'BSTV-Synthetic-QA/1.0',
        'Referer': 'https://example.invalid/fixture',
      },
    );
    await play('xtream-movie-encoding', xtream.movie('11', 'mp4'));
    await play('xtream-series-encoding', xtream.series('22', 'mkv'));
    await play('xtream-live-encoding', xtream.live('33'), live: true);
    await play('transient-503', Uri.parse('$base/flaky'), live: true);
    await play('interruption', Uri.parse('$base/interrupt'), live: true);
    for (final status in [401, 403, 404]) {
      await play(
        'http-$status',
        Uri.parse('$base/status/$status'),
        live: true,
        expectedStatus: status,
      );
    }
    await play(
      'http-503-exhaustion',
      Uri.parse('$base/status/503'),
      live: true,
      expectedStatus: 503,
      exhaust: true,
    );
    await play(
      'untrusted-tls',
      Uri.parse('https://localhost:${badTls.port}/file.mp4'),
      live: true,
      expectedDetail: BackendFailureDetail.tlsCertificate,
    );
    await play(
      'dns-failure',
      Uri.parse('http://bstv-qa-no-such-host.invalid/file.ts'),
      expectedDetail: BackendFailureDetail.dnsResolution,
    );
    await play(
      'timeout',
      Uri.parse('$base/timeout'),
      expectedDetail: BackendFailureDetail.connectionTimeout,
    );
    final external = Platform.environment['BSTV_QA_PUBLIC_MEDIA'];
    if (external != null && external.isNotEmpty) {
      await play('public-https-media', Uri.parse(external));
      stdout.writeln('NATIVE_PUBLIC_MEDIA_PASS');
    } else {
      stdout.writeln(
        'NATIVE_PUBLIC_MEDIA_NOT_TESTED endpoint unavailable before native test',
      );
    }
    stdout.writeln('NATIVE_NETWORK_CONTROLLED_ALL_PASS');
  } finally {
    for (final server in [http, https, badTls]) {
      await server.close(force: true);
    }
  }
}
