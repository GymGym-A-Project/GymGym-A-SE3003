import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:gymgym_a/app.dart';
import 'package:gymgym_a/core/firebase_bootstrap.dart';
import 'package:gymgym_a/core/router.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/data/repositories/firestore_workout_session_repository.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice_providers.dart';
import 'package:gymgym_a/features/analyzer/plateau_review.dart';

/// Fixed decision for the integration boundary, NOT the US-13 algorithm.
class _FixtureRuleEngine implements PlateauRuleEngine {
  @override
  Set<String> stalledExerciseIds(
    List<WorkoutSession> sessions, {
    required DateTime now,
  }) => {'0025'};
}

class _RecordingClient extends http.BaseClient {
  final delegate = http.Client();
  int? status;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = (request as http.Request).body;
    expect(body, isNot(contains('private')));
    expect(body, isNot(contains('@example.com')));
    final response = await delegate.send(request);
    status = response.statusCode;
    return response;
  }

  @override
  void close() => delegate.close();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android history to authenticated Functions emulator and advisory UI',
    (tester) async {
      expect(const bool.fromEnvironment('USE_FIREBASE_EMULATORS'), isTrue);
      await initializeFirebase();
      final db = FirebaseFirestore.instance;
      expect(db.settings.host, endsWith(':8080'));
      final auth = FirebaseAuth.instance;
      await auth.createUserWithEmailAndPassword(
        email:
            'private-proxy-${DateTime.now().microsecondsSinceEpoch}@example.com',
        password: 'GymGym-test-123!',
      );
      final uid = auth.currentUser!.uid;
      final repository = FirestoreWorkoutSessionRepository(db, uid);
      final now = DateTime.now().toUtc();
      ProviderContainer? container;
      final clients = <_RecordingClient>[];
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
                  sets: [SetEntry(weightKg: 60, reps: 8)],
                ),
              ],
            ),
          );
        }
        container = ProviderContainer(
          overrides: [
            plateauRuleEngineProvider.overrideWithValue(_FixtureRuleEngine()),
            plateauHttpClientFactoryProvider.overrideWithValue(() {
              final client = _RecordingClient();
              clients.add(client);
              return client;
            }),
          ],
        );
        final config = container.read(plateauAdviceClientProvider);
        expect(config.endpoint!.scheme, 'http');
        expect({
          '127.0.0.1',
          '10.0.2.2',
          'localhost',
        }, contains(config.endpoint!.host));
        // Warm local Auth verification/function startup without invoking Gemini.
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
        final clock = Stopwatch()..start();
        await tester.ensureVisible(find.byKey(const ValueKey('explain-0025')));
        await tester.tap(find.byKey(const ValueKey('explain-0025')));
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 15),
        );
        clock.stop();
        expect(clock.elapsedMilliseconds, lessThan(5000));
        expect(clients, hasLength(1));
        expect(clients.single.status, 200);
        expect(find.text(plateauDisclaimer), findsWidgets);
        expect(
          find.text('Plateau detected by your training rules.'),
          findsOneWidget,
        );
        final ai = find.text('AI explanation').evaluate().isNotEmpty;
        expect(
          ai || find.text('Library alternatives').evaluate().isNotEmpty,
          isTrue,
        );
        debugPrint(
          'US14_ANDROID source=${ai ? "gemini" : "fallback"} http=200 elapsedMs=${clock.elapsedMilliseconds}; rule engine is a fixture',
        );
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
  );
}
