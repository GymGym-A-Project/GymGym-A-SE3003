import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gymgym_a/data/exercise_catalog.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice_client.dart';

class TrackingClient extends MockClient {
  TrackingClient(super.handler);
  bool closed = false;
  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  final catalog = ExerciseCatalog.parse(
    File('assets/data/exercises.json').readAsStringSync(),
  );
  final exercises = {
    '0025': [PlateauMetric(maxWeightKg: 60, totalVolume: 480)],
  };
  final allowed = ['0030', '0033', '0003'];
  final endpoint = Uri.parse(
    'https://europe-west1-gymgym-a.cloudfunctions.net/explainPlateau',
  );
  String ai() => jsonEncode({
    'source': 'gemini',
    'explanation': 'Your recent metrics are similar.',
    'alternatives': ['0030', '0033'],
  });
  Future<PlateauAdvice> send(PlateauAdviceClient client) => client.explain(
    exercises: exercises,
    allowedExerciseIds: allowed,
    catalog: catalog,
  );

  test(
    'HTTP header carries token while body contains only projected metrics',
    () async {
      final httpClient = TrackingClient((request) async {
        expect(request.method, 'POST');
        expect(request.followRedirects, isFalse);
        expect(request.headers['Authorization'], 'Bearer private-token');
        expect(request.headers['Content-Type'], contains('application/json'));
        expect(request.body, isNot(contains('private-token')));
        expect(jsonDecode(request.body), {
          'summary': {
            'exercises': [
              {
                'exerciseId': '0025',
                'sessions': [
                  {'maxWeightKg': 60.0, 'totalVolume': 480.0},
                ],
              },
            ],
          },
          'allowedExerciseIds': allowed,
        });
        return http.Response(ai(), 200);
      });
      final result = await send(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => 'private-token',
          createHttpClient: () => httpClient,
        ),
      );
      expect(result.isFallback, isFalse);
      expect(result.alternatives.map((e) => e.id), ['0030', '0033']);
      expect(httpClient.closed, isTrue);
    },
  );

  test('expired authentication, HTTP errors, redirects and malformed output use local fallback', () async {
    for (final status in [401, 403, 429, 500, 302, 200]) {
      final result = await send(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => 'token',
          createHttpClient: () =>
              MockClient((_) async => http.Response('invalid JSON', status)),
        ),
      );
      expect(result.isFallback, isTrue, reason: 'HTTP $status');
      expect(result.alternatives.map((e) => e.id), allowed);
    }
    for (final token in <String?>[null, '']) {
      var calls = 0;
      final result = await send(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => token,
          createHttpClient: () => MockClient((_) async {
            calls++;
            return http.Response(ai(), 200);
          }),
        ),
      );
      expect(result.isFallback, isTrue);
      expect(calls, 0);
    }
    final result = await send(
      PlateauAdviceClient(
        endpoint: endpoint,
        idToken: () async => throw const SocketException('offline'),
      ),
    );
    expect(result.isFallback, isTrue);
  });

  test(
    'missing configuration and insecure destinations never acquire a token',
    () async {
      for (final uri in <Uri?>[
        null,
        Uri.parse('http://example.com/explain'),
        Uri.parse('https://example.com/path?token=secret'),
      ]) {
        var calls = 0;
        final result = await send(
          PlateauAdviceClient(
            endpoint: uri,
            idToken: () async {
              calls++;
              return 'token';
            },
          ),
        );
        expect(result.isFallback, isTrue);
        expect(calls, 0);
      }
    },
  );

  test(
    'deadline covers token wait and late token cannot start an HTTP request',
    () async {
      final token = Completer<String?>();
      var calls = 0;
      final httpClient = TrackingClient((_) async {
        calls++;
        return http.Response(ai(), 200);
      });
      final client = PlateauAdviceClient(
        endpoint: endpoint,
        idToken: () => token.future,
        createHttpClient: () => httpClient,
        deadline: const Duration(milliseconds: 30),
      );
      final result = await send(client);
      expect(result.isFallback, isTrue);
      expect(httpClient.closed, isTrue);
      token.complete('late-token');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(calls, 0);
      expect(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => null,
        ).deadline,
        const Duration(milliseconds: 4500),
      );
    },
  );

  test(
    'stalled and oversized response bodies fall back and close transport',
    () async {
      final stalled = Completer<http.Response>();
      final httpClient = TrackingClient((_) => stalled.future);
      final result = await send(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => 'token',
          createHttpClient: () => httpClient,
          deadline: const Duration(milliseconds: 30),
        ),
      );
      expect(result.isFallback, isTrue);
      expect(httpClient.closed, isTrue);
      stalled.complete(http.Response(ai(), 200));
      final oversized = await send(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => 'token',
          createHttpClient: () =>
              MockClient((_) async => http.Response('x' * 65537, 200)),
        ),
      );
      expect(oversized.isFallback, isTrue);
    },
  );

  test(
    'deadline includes a response body that never finishes decoding',
    () async {
      final chunks = StreamController<List<int>>();
      final client = MockClient.streaming(
        (request, body) async => http.StreamedResponse(chunks.stream, 200),
      );
      final result = await send(
        PlateauAdviceClient(
          endpoint: endpoint,
          idToken: () async => 'token',
          createHttpClient: () => client,
          deadline: const Duration(milliseconds: 30),
        ),
      );
      expect(result.isFallback, isTrue);
      await chunks.close();
    },
  );

  test(
    'native loopback HTTP sends a real request and refuses redirects',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final received = Completer<void>();
      server.listen((request) async {
        expect(
          request.headers.value(HttpHeaders.authorizationHeader),
          'Bearer native-token',
        );
        expect(
          jsonDecode(await utf8.decoder.bind(request).join())['summary'],
          isA<Map>(),
        );
        request.response
          ..statusCode = 200
          ..write(ai());
        await request.response.close();
        received.complete();
      });
      final result = await send(
        PlateauAdviceClient(
          endpoint: Uri.parse('http://127.0.0.1:${server.port}/explainPlateau'),
          allowEmulatorHttp: true,
          idToken: () async => 'native-token',
        ),
      );
      await received.future.timeout(const Duration(seconds: 2));
      expect(result.isFallback, isFalse);
    },
  );
}
