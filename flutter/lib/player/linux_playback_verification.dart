// Explicit installed-binary QA only. Never opens app databases or preferences.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/models.dart';
import 'media_kit_engine.dart';
import 'linux_network_verification.dart';
import 'play_request.dart';
import 'player_model.dart';
import 'player_prefs.dart';
import 'player_system.dart';

class _Host extends PlayerHost {
  PlayRequest? next;
  int saves = 0;
  @override
  void saveProgress(PlayRequest r, double p, double d) {
    if (p > 0) saves++;
  }

  @override
  bool isFavorite(Item item) => false;
  @override
  Future<void> toggleFavorite(Item item) async {}
  @override
  bool hasDetails(Item item) => false;
  @override
  void showDetails(Item item) {}
  @override
  PlayRequest? zap(PlayRequest current, int step) => next;
  @override
  PlayRequest? nextEpisode(PlayRequest current) => next;
  @override
  String? liveProgramme(PlayRequest request) => null;
  @override
  void closePlayer() {}
}

Future<void> runLinuxPlaybackVerification(List<String> arguments) async {
  if (!Platform.isLinux) throw UnsupportedError('Linux native QA only');
  final directory = arguments
      .firstWhere((a) => a.startsWith('--fixture-dir='))
      .substring('--fixture-dir='.length);
  final movie = File('$directory/fixture.mp4');
  final transport = File('$directory/fixture.ts');
  if (!movie.existsSync() || !transport.existsSync())
    throw StateError('Synthetic fixtures missing');
  final surface = ValueNotifier<Widget>(const SizedBox());
  runApp(
    MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<Widget>(
          valueListenable: surface,
          builder: (_, child, _) => child,
        ),
      ),
    ),
  );
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  var liveRequests = 0;
  server.listen((request) async {
    if (request.uri.path != '/fixture.ts') {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    liveRequests++;
    request.response.headers.contentType = ContentType('video', 'mp2t');
    request.response.contentLength = await transport.length();
    try {
      await request.response.addStream(transport.openRead());
    } catch (_) {}
    await request.response.close();
  });
  final live = Uri.parse('http://127.0.0.1:${server.port}/fixture.ts');
  Future<void> waitFor(bool Function() condition, String description) async {
    final deadline = DateTime.now().add(const Duration(seconds: 25));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline))
        throw StateError('Timed out: $description');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  try {
    for (final kind in [
      'movie-auto',
      'series-software',
      'live-auto',
      'repeat-auto',
      'repeat-software',
    ]) {
      final engine = MediaKitEngine(
        hwdec: kind.contains('software') ? 'no' : null,
      );
      final host = _Host();
      final isLive = kind.startsWith('live');
      final request = PlayRequest(
        title: kind,
        url: isLive ? live : movie.uri,
        isLive: isLive,
      );
      surface.value = engine.buildVideo(BoxFit.contain);
      final model = PlayerModel(
        host: host,
        request: request,
        engine: engine,
        system: PlayerSystem(),
        prefs: PlayerPrefs(autoNextEpisode: false),
      );
      final stateLog = Timer.periodic(const Duration(seconds: 2), (_) {
        final d = engine.diagnostics;
        stdout.writeln(
          'NATIVE_STATE $kind pos=${engine.position} duration=${engine.duration} '
          'size=${engine.videoWidth}x${engine.videoHeight} codecs=${d.videoCodec}/${d.audioCodec} '
          'output=${d.outputReady} paused=${engine.paused} buffering=${engine.buffering} error=${engine.lastError}',
        );
      });
      try {
        await waitFor(
          () =>
              engine.position > 0.7 &&
              engine.videoWidth > 0 &&
              engine.videoHeight > 0 &&
              engine.diagnostics.outputReady &&
              engine.diagnostics.audioCodec != null &&
              engine.diagnostics.videoCodec != null,
          '$kind native video/audio progression (${engine.lastError})',
        );
        await engine.firstFrameRendered.timeout(const Duration(seconds: 15));
        if (kind.startsWith('series')) {
          host.next = PlayRequest(
            title: 'episode-two',
            url: movie.uri,
            isLive: false,
            start: 2,
          );
          model.goNext();
          await waitFor(
            () => model.request.title == 'episode-two' && engine.position > 2.6,
            'next episode/resume',
          );
        }
        if (isLive) {
          await waitFor(
            () => engine.position > 1.5,
            'first live channel progression',
          );
          final previousRequests = liveRequests;
          host.next = PlayRequest(
            title: 'channel-two',
            url: live.replace(query: 'channel=two'),
            isLive: true,
          );
          model.zap(1);
          await waitFor(
            () => engine.position < 0.5,
            'live channel position reset',
          );
          await waitFor(
            () =>
                model.request.title == 'channel-two' &&
                liveRequests > previousRequests &&
                engine.position > 0.7 &&
                engine.diagnostics.audioCodec != null,
            'new HTTP channel opened and advanced',
          );
        }
        stdout.writeln(
          'NATIVE_PLAYBACK_PASS $kind position=${engine.position.toStringAsFixed(2)} '
          'video=${engine.videoWidth}x${engine.videoHeight} audio=${engine.diagnostics.audioCodec} '
          'hwdec=${await engine.activeHardwareDecoder} frame=rendered',
        );
      } finally {
        stateLog.cancel();
        model.dispose();
        surface.value = const SizedBox();
        await engine.disposeAndWait().timeout(const Duration(seconds: 25));
      }
    }
    // Dispose before the controller's first frame / queued media load completes.
    final early = MediaKitEngine();
    surface.value = early.buildVideo(BoxFit.contain);
    early.load(movie.uri.toString());
    await early.disposeAndWait().timeout(const Duration(seconds: 25));
    early.load(movie.uri.toString()); // disposed load must be ignored
    surface.value = const SizedBox();
    stdout.writeln('NATIVE_PLAYBACK_PASS immediate-dispose');
    final bad = MediaKitEngine();
    surface.value = bad.buildVideo(BoxFit.contain);
    bad.load('http://127.0.0.1:${server.port}/missing');
    await waitFor(() => bad.lastError != null, 'graceful HTTP 404');
    await bad.disposeAndWait().timeout(const Duration(seconds: 25));
    surface.value = const SizedBox();
    stdout.writeln('NATIVE_PLAYBACK_PASS graceful-failure');
    // media_kit defers native handle destruction by five seconds.
    await Future<void>.delayed(const Duration(seconds: 6));
    await verifyLinuxNetwork(
      directory,
      (widget) => surface.value = widget,
      _Host.new,
    );
    stdout.writeln('NATIVE_PLAYBACK_ALL_PASS');
    await stdout.flush();
    exit(0);
  } catch (error, stack) {
    stderr.writeln('NATIVE_PLAYBACK_FAIL $error\n$stack');
    exit(1);
  } finally {
    await server.close(force: true);
  }
}
