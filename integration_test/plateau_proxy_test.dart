import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:gymgym_a/app.dart';
import 'package:gymgym_a/core/firebase_bootstrap.dart';
import 'package:gymgym_a/core/router.dart';
import 'package:gymgym_a/data/exercise_catalog.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/data/repositories/firestore_workout_session_repository.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice_card.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice_providers.dart';
import 'package:gymgym_a/features/analyzer/plateau_review.dart';
import 'package:gymgym_a/features/analyzer/plateau_rules.dart';

enum _Transport { real, offline, stalled }

/// Checks the complete JSON schema, including nested keys, before it leaves
/// Android. Only status/source/count are logged; tokens and bodies stay private.
class _RecordingClient extends http.BaseClient {
  _RecordingClient(this.mode, this.allowed, this.known, this.forbidden);

  final _Transport mode;
  final Set<String> allowed;
  final Set<String> known;
  final List<String> forbidden;
  final delegate = http.Client();
  final pending = Completer<http.StreamedResponse>();
  int? status;
  String? source;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = (request as http.Request).body;
    final token = request.headers['Authorization'];
    expect(token != null && token.startsWith('Bearer '), isTrue);
    for (final value in [...forbidden, token!, token.substring(7)]) {
      expect(
        body.contains(value) || request.url.toString().contains(value),
        isFalse,
        reason: 'Private data must not appear in the body or URL',
      );
    }
    final json = jsonDecode(body) as Map<String, dynamic>;
    expect(json.keys, unorderedEquals(['summary', 'allowedExerciseIds']));
    expect(json['allowedExerciseIds'], unorderedEquals(allowed));
    final summary = json['summary'] as Map<String, dynamic>;
    expect(summary.keys, ['exercises']);
    final exercises = summary['exercises'] as List;
    expect(exercises, hasLength(1));
    final exercise = exercises.single as Map<String, dynamic>;
    expect(exercise.keys, unorderedEquals(['exerciseId', 'sessions']));
    expect(exercise['exerciseId'], '0025');
    expect(exercise['sessions'], hasLength(3));
    for (final metric in exercise['sessions'] as List) {
      expect(metric, {'maxWeightKg': 60.0, 'totalVolume': 1440.0});
    }
    if (mode == _Transport.offline) {
      throw http.ClientException('Deliberately unavailable test transport');
    }
    if (mode == _Transport.stalled) return pending.future;

    final response = await delegate.send(request);
    status = response.statusCode;
    final bytes = await response.stream.toBytes();
    expect(bytes.length, lessThanOrEqualTo(65536));
    expect(status, 200);
    final result = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    source = result['source'] as String;
    expect(source, isIn(['gemini', 'fallback']));
    final alternatives = (result['alternatives'] as List).cast<String>();
    expect(alternatives.length, inInclusiveRange(2, 3));
    expect(alternatives.toSet(), hasLength(alternatives.length));
    expect(
      alternatives.every((id) => known.contains(id) && allowed.contains(id)),
      isTrue,
    );
    expect(result['disclaimer'], plateauDisclaimer);
    return http.StreamedResponse(
      Stream.value(bytes),
      response.statusCode,
      headers: response.headers,
    );
  }

  @override
  void close() {
    closed = true;
    delegate.close();
    if (mode == _Transport.stalled && !pending.isCompleted) {
      pending.completeError(http.ClientException('Test transport cancelled'));
    }
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real rules: ten Android AI runs, anonymous payload and bounded fallback',
    (tester) async {
      expect(kDebugMode, isTrue, reason: 'Local HTTP proxy is debug-only');
      expect(const bool.fromEnvironment('USE_FIREBASE_EMULATORS'), isTrue);
      await initializeFirebase();
      final db = FirebaseFirestore.instance;
      expect(db.settings.host, endsWith(':8080'));
      final auth = FirebaseAuth.instance;
      final email =
          'private-proxy-${DateTime.now().microsecondsSinceEpoch}@example.com';
      await auth.createUserWithEmailAndPassword(
        email: email,
        password: 'GymGym-test-123!',
      );
      final uid = auth.currentUser!.uid;
      final repository = FirestoreWorkoutSessionRepository(db, uid);
      final now = DateTime.now().toUtc();
      ProviderContainer? container;
      final clients = <_RecordingClient>[];
      var mode = _Transport.real;
      try {
        for (var i = 1; i <= 3; i++) {
          final date = now.subtract(Duration(days: i));
          await repository.save(
            WorkoutSession(
              id: 'private-session-$i',
              routineId: 'private-routine',
              startedAt: date,
              finishedAt: date.add(const Duration(minutes: 10)),
              exercises: [
                WorkoutExercise(
                  exerciseId: '0025',
                  sets: List.generate(
                    3,
                    (_) => SetEntry(weightKg: 60, reps: 8),
                  ),
                ),
                WorkoutExercise(
                  exerciseId: '0033',
                  sets: [SetEntry(weightKg: 30 + (3 - i) * 5.0, reps: 8)],
                ),
              ],
            ),
          );
        }
        final catalog = await const ExerciseCatalog().load();
        final known = catalog.map((e) => e.id).toSet();
        expect(known, hasLength(152));
        final allowed = <String>{};
        container = ProviderContainer(
          overrides: [
            plateauHttpClientFactoryProvider.overrideWithValue(() {
              final client = _RecordingClient(mode, allowed, known, [
                uid,
                email,
                'private',
              ]);
              clients.add(client);
              return client;
            }),
          ],
        );
        expect(
          container.read(plateauRuleEngineProvider),
          isA<AppPlateauRules>(),
        );
        // Keep auto-disposed history/review providers alive until the UI mounts.
        // The container owns this subscription and closes it in finally.
        container.listen(plateauReviewProvider, (_, _) {});
        final review = await container.read(plateauReviewProvider.future);
        expect(review.sessionCount, 3);
        expect(review.findings.map((f) => f.exercise.id), ['0025']);
        allowed.addAll(review.findings.single.allowedExerciseIds);
        expect(allowed.length, greaterThanOrEqualTo(2));
        expect(allowed.intersection({'0025', '0033'}), isEmpty);
        final config = container.read(plateauAdviceClientProvider);
        expect(config.endpoint!.scheme, 'http');
        expect({
          '127.0.0.1',
          '10.0.2.2',
          'localhost',
        }, contains(config.endpoint!.host));
        // Warm local Auth/function startup without spending a Gemini request.
        final warm = await http
            .post(
              config.endpoint!,
              headers: {
                'Authorization':
                    'Bearer ${await auth.currentUser!.getIdToken()}',
                'Content-Type': 'application/json',
              },
              body: '{}',
            )
            .timeout(const Duration(seconds: 20));
        expect(warm.statusCode, 200);
        expect(jsonDecode(warm.body)['source'], 'fallback');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const GymGymApp(),
          ),
        );
        await tester.pumpAndSettle();
        container.read(appRouterProvider).go(AppRoutes.analyzer);
        await tester.pumpAndSettle();
        expect(find.text('3 completed workouts'), findsOneWidget);
        expect(find.byKey(const ValueKey('explain-0033')), findsNothing);

        Future<int> tapAndCheck() async {
          final button = find.byKey(const ValueKey('explain-0025'));
          await tester.ensureVisible(button);
          final requestCount = clients.length;
          final clock = Stopwatch()..start();
          await tester.tap(button);
          await tester.pumpAndSettle(
            const Duration(milliseconds: 50),
            EnginePhase.sendSemanticsUpdate,
            const Duration(seconds: 20),
          );
          clock.stop();
          expect(clients, hasLength(requestCount + 1));
          expect(clients.last.closed, isTrue);
          expect(
            find.text('Plateau detected by your training rules.'),
            findsOneWidget,
          );
          expect(find.text(plateauDisclaimer), findsWidgets);
          final card = tester.widget<PlateauAdviceCard>(
            find.byType(PlateauAdviceCard),
          );
          expect(card.advice.alternatives.length, inInclusiveRange(2, 3));
          expect(
            card.advice.alternatives.every(
              (e) => known.contains(e.id) && allowed.contains(e.id),
            ),
            isTrue,
          );
          expect(
            card.advice.isFallback,
            mode != _Transport.real || clients.last.source != 'gemini',
          );
          return clock.elapsedMilliseconds;
        }

        final warmMs = await tapAndCheck();
        debugPrint(
          'QA_WP07_WARMUP mode=debug engine=AppPlateauRules elapsedMs=$warmMs source=${clients.last.source ?? "fallback"}',
        );
        final timings = <int>[];
        var gemini = 0;
        for (var run = 1; run <= 10; run++) {
          final elapsed = await tapAndCheck();
          timings.add(elapsed);
          if (clients.last.source == 'gemini') gemini++;
          debugPrint(
            'QA_WP07_RUN run=$run elapsedMs=$elapsed http=${clients.last.status ?? "none"} source=${clients.last.source ?? "fallback"} pii=absent whitelist=passed disclaimer=visible',
          );
        }
        final sorted = timings.toList()..sort();
        final median = (sorted[4] + sorted[5]) / 2;
        debugPrint(
          'QA_WP07_02_TIMING mode=debug engine=AppPlateauRules warmup=1 runs=10 minMs=${sorted.first} medianMs=$median maxMs=${sorted.last} gemini=$gemini fallback=${10 - gemini}',
        );
        expect(median, lessThan(5000));
        expect(
          gemini,
          greaterThan(0),
          reason: 'Fallback-only runs do not verify the real Gemini path',
        );

        final fallbackIds = <List<String>>[];
        for (final failure in [_Transport.offline, _Transport.stalled]) {
          mode = failure;
          final elapsed = await tapAndCheck();
          expect(find.text('Library alternatives'), findsOneWidget);
          final advice = tester
              .widget<PlateauAdviceCard>(find.byType(PlateauAdviceCard))
              .advice;
          fallbackIds.add(advice.alternatives.map((e) => e.id).toList());
          expect(elapsed, lessThan(5000));
          if (failure == _Transport.stalled) {
            expect(elapsed, greaterThanOrEqualTo(4400));
          }
          debugPrint(
            'QA_WP07_FALLBACK scenario=${failure.name} elapsedMs=$elapsed source=fallback whitelist=passed disclaimer=visible',
          );
        }
        expect(fallbackIds[0], fallbackIds[1]);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        container?.dispose();
        for (var i = 1; i <= 3; i++) {
          await db.doc('users/$uid/workouts/private-session-$i').delete();
        }
        repository.dispose();
        await auth.currentUser?.delete();
        await auth.signOut();
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
