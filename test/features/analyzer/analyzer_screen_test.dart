import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymgym_a/app.dart';
import 'package:gymgym_a/data/auth/auth_providers.dart';
import 'package:gymgym_a/core/router.dart';
import 'package:gymgym_a/data/exercise_catalog.dart';
import 'package:gymgym_a/data/repositories/fake_workout_session_repository.dart';
import 'package:gymgym_a/data/repositories/workout_session_providers.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice_client.dart';
import 'package:gymgym_a/features/analyzer/plateau_advice_providers.dart';
import 'package:gymgym_a/features/analyzer/plateau_review.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../helpers/routine_app.dart';
import 'plateau_review_test.dart' show FixturePlateauEngine, reviewSession;

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  final catalog = ExerciseCatalog.parse(
    File('assets/data/exercises.json').readAsStringSync(),
  );

  testWidgets(
    'a late result is discarded after sign out and not shown to another user',
    (tester) async {
      final response = Completer<http.Response>();
      final sessions = FakeWorkoutSessionRepository(
        sessions: [
          reviewSession(
            'private-session',
            now.subtract(const Duration(days: 1)),
          ),
        ],
      );
      addTearDown(sessions.dispose);
      await pumpRoutineApp(
        tester,
        location: AppRoutes.analyzer,
        exercises: catalog,
        overrides: [
          workoutSessionRepositoryProvider.overrideWithValue(sessions),
          plateauClockProvider.overrideWithValue(() => now),
          plateauRuleEngineProvider.overrideWithValue(
            FixturePlateauEngine({'0025'}),
          ),
          plateauAdviceClientProvider.overrideWithValue(
            PlateauAdviceClient(
              endpoint: Uri.parse('https://example.test/explain'),
              idToken: () async => 'token',
              createHttpClient: () => MockClient((_) => response.future),
            ),
          ),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(GymGymApp)),
      );
      await tester.tap(find.byKey(const ValueKey('explain-0025')));
      await tester.pump();
      await tester.pump();
      await container.read(authRepositoryProvider).signOut();
      await tester.pumpAndSettle();
      response.complete(
        http.Response(
          jsonEncode({
            'source': 'gemini',
            'explanation': 'Previous user secret explanation',
            'alternatives': ['0030', '0033'],
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Previous user secret explanation'), findsNothing);
      await container
          .read(authRepositoryProvider)
          .register(email: 'other@example.com', password: 'another-password');
      await tester.pumpAndSettle();
      container.read(appRouterProvider).go(AppRoutes.analyzer);
      await tester.pumpAndSettle();
      expect(find.text('Previous user secret explanation'), findsNothing);
      expect(find.text('Explain plateau'), findsOneWidget);
    },
  );
  testWidgets(
    'real history flows through rule adapter, anonymous HTTP and AI UI',
    (tester) async {
      var calls = 0;
      final response = Completer<http.Response>();
      final sessions = FakeWorkoutSessionRepository(
        sessions: [
          reviewSession(
            'private-session',
            now.subtract(const Duration(days: 1)),
          ),
        ],
      );
      addTearDown(sessions.dispose);
      final client = PlateauAdviceClient(
        endpoint: Uri.parse('https://example.test/explain'),
        idToken: () async => 'private-token',
        createHttpClient: () => MockClient((request) async {
          calls++;
          expect(request.body, isNot(contains('private')));
          expect(request.body, isNot(contains('test-user')));
          expect(request.body, isNot(contains('test@example.com')));
          final allowed =
              (jsonDecode(request.body)['allowedExerciseIds'] as List)
                  .cast<String>();
          return response.future.then(
            (_) => http.Response(
              jsonEncode({
                'source': 'gemini',
                'explanation': 'A fixture explanation.',
                'alternatives': allowed.take(2).toList(),
              }),
              200,
            ),
          );
        }),
      );
      await pumpRoutineApp(
        tester,
        location: AppRoutes.analyzer,
        exercises: catalog,
        overrides: [
          workoutSessionRepositoryProvider.overrideWithValue(sessions),
          plateauClockProvider.overrideWithValue(() => now),
          plateauRuleEngineProvider.overrideWithValue(
            FixturePlateauEngine({'0025'}),
          ),
          plateauAdviceClientProvider.overrideWithValue(client),
        ],
      );
      expect(
        find.text('Plateau detected by your training rules.'),
        findsOneWidget,
      );
      expect(calls, 0);
      await tester.tap(find.byKey(const ValueKey('explain-0025')));
      await tester.pump();
      await tester.pump();
      expect(calls, 1);
      expect(find.text('Getting explanation…'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('explain-0025')))
            .onPressed,
        isNull,
      );
      response.complete(http.Response('', 200));
      await tester.pumpAndSettle();
      expect(find.text('A fixture explanation.'), findsOneWidget);
      expect(find.text(plateauDisclaimer), findsWidgets);
      final alternative = find
          .text(
            catalog
                .firstWhere(
                  (e) =>
                      e.id != '0025' &&
                      e.primaryMuscle ==
                          catalog
                              .firstWhere((e) => e.id == '0025')
                              .primaryMuscle,
                )
                .name,
          )
          .last;
      await tester.ensureVisible(alternative);
      await tester.tap(alternative);
      await tester.pumpAndSettle();
      expect(find.text('INSTRUCTIONS'), findsWidgets);
    },
  );

  testWidgets(
    'offline fallback preserves rule result and missing engine has no AI button',
    (tester) async {
      final sessions = FakeWorkoutSessionRepository(
        sessions: [reviewSession('one', now.subtract(const Duration(days: 1)))],
      );
      addTearDown(sessions.dispose);
      Future<void> pump({required bool engine}) => pumpRoutineApp(
        tester,
        location: AppRoutes.analyzer,
        exercises: catalog,
        overrides: [
          workoutSessionRepositoryProvider.overrideWithValue(sessions),
          plateauClockProvider.overrideWithValue(() => now),
          plateauRuleEngineProvider.overrideWithValue(
            engine ? FixturePlateauEngine({'0025'}) : null,
          ),
          plateauAdviceClientProvider.overrideWithValue(
            PlateauAdviceClient(
              endpoint: null,
              idToken: () async => throw StateError('Must not request token'),
            ),
          ),
        ],
      );
      await pump(engine: true);
      await tester.tap(find.byKey(const ValueKey('explain-0025')));
      await tester.pumpAndSettle();
      expect(find.text('Library alternatives'), findsOneWidget);
      expect(
        find.text('Plateau detected by your training rules.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(engine: false);
      expect(
        find.text('Automatic plateau analysis is not available yet.'),
        findsOneWidget,
      );
      expect(find.text('Explain plateau'), findsNothing);
    },
  );
}
