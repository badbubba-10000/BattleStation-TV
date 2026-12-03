import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptvmac/player/network_failure_probe.dart';

void main() {
  test('failed-open transport status is labeled and uses bounded range and request headers', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      expect(request.headers.value('range'), 'bytes=0-0');
      expect(request.headers.value('user-agent'), 'Synthetic native UA');
      expect(
        request.headers.value('referer'),
        'https://example.invalid/fixture',
      );
      request.response.statusCode = int.parse(request.uri.pathSegments.last);
      await request.response.close();
    });
    try {
      for (final status in [401, 403, 404, 503]) {
        final issue = await probeNetworkFailure(
          Uri.parse('http://127.0.0.1:${server.port}/$status'),
          userAgent: 'Synthetic native UA',
          headers: {'Referer': 'https://example.invalid/fixture'},
        );
        expect(issue?.httpStatus, status);
        expect(issue?.transportCheck, isTrue);
        expect(issue?.retryable, status == 503);
        expect(issue?.message, isNot(contains('127.0.0.1')));
      }
    } finally {
      await server.close(force: true);
    }
  });
  test('successful follow-up cannot invent a native failure cause', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      r.response.statusCode = 200;
      await r.response.close();
    });
    try {
      expect(
        await probeNetworkFailure(
          Uri.parse('http://127.0.0.1:${server.port}/media'),
        ),
        isNull,
      );
    } finally {
      await server.close(force: true);
    }
  });
  test('non-network media never causes a follow-up request', () async {
    expect(await probeNetworkFailure(Uri.file('/synthetic/media.mp4')), isNull);
  });
}
