import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgym_a/data/exercise_catalog.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/features/analyzer/plateau_review.dart';

/// Fixture adapter, deliberately not the US-13 detection algorithm.
class FixturePlateauEngine implements PlateauRuleEngine {
  FixturePlateauEngine(this.flags);
  final Set<String> flags;
  List<WorkoutSession> seen = [];
  @override
  Set<String> stalledExerciseIds(
    List<WorkoutSession> sessions, {
    required DateTime now,
  }) {
    seen = sessions;
    return flags;
  }
}

WorkoutSession reviewSession(
  String id,
  DateTime date, {
  bool finished = true,
  double weight = 60,
  int reps = 8,
  String exerciseId = '0025',
}) => WorkoutSession(
  id: id,
  routineId: 'private-routine',
  startedAt: date,
  finishedAt: finished ? date.add(const Duration(minutes: 1)) : null,
  exercises: [
    WorkoutExercise(
      exerciseId: exerciseId,
      sets: [SetEntry(weightKg: weight, reps: reps)],
    ),
  ],
);

void main() {
  final now = DateTime.utc(2026, 12, 6, 12);
  final catalog = ExerciseCatalog.parse(
    File('assets/data/exercises.json').readAsStringSync(),
  );
  test(
    'only completed in-window sessions reach local rules, ordered oldest first',
    () {
      final engine = FixturePlateauEngine({'0025', 'unknown'});
      final review = buildPlateauReview(
        catalog: catalog,
        now: now,
        engine: engine,
        sessions: [
          reviewSession(
            'recent',
            now.subtract(const Duration(days: 1)),
            weight: 65,
          ),
          reviewSession('old', now.subtract(const Duration(days: 31))),
          reviewSession(
            'start',
            now.subtract(const Duration(days: 30)),
            weight: 50,
          ),
          reviewSession(
            'unfinished',
            now.subtract(const Duration(days: 2)),
            finished: false,
          ),
          reviewSession('future', now.add(const Duration(days: 1))),
        ],
      );
      expect(engine.seen.map((s) => s.id), ['start', 'recent']);
      expect(review.sessionCount, 2);
      expect(review.findings.single.metrics.map((m) => m.maxWeightKg), [
        50,
        65,
      ]);
      expect(
        review.findings.single.allowedExerciseIds,
        isNot(contains('0025')),
      );
      expect(
        review.findings.single.allowedExerciseIds.length,
        greaterThanOrEqualTo(2),
      );
      for (final id in review.findings.single.allowedExerciseIds) {
        expect(
          catalog.firstWhere((e) => e.id == id).primaryMuscle,
          review.findings.single.exercise.primaryMuscle,
        );
      }
    },
  );
  test('no engine never invents a plateau; no flags never requests AI', () {
    final sessions = [
      reviewSession('one', now.subtract(const Duration(days: 1))),
    ];
    final missing = buildPlateauReview(
      catalog: catalog,
      now: now,
      engine: null,
      sessions: sessions,
    );
    expect(missing.engineAvailable, isFalse);
    expect(missing.findings, isEmpty);
    final clear = buildPlateauReview(
      catalog: catalog,
      now: now,
      engine: FixturePlateauEngine({}),
      sessions: sessions,
    );
    expect(clear.engineAvailable, isTrue);
    expect(clear.findings, isEmpty);
  });
  test(
    'bodyweight uses total reps in anonymous metrics, not zero kg volume',
    () {
      final review = buildPlateauReview(
        catalog: catalog,
        now: now,
        engine: FixturePlateauEngine({'0025'}),
        sessions: [
          reviewSession(
            'one',
            now.subtract(const Duration(days: 1)),
            weight: 0,
            reps: 12,
          ),
        ],
      );
      expect(review.findings.single.metrics.single.maxWeightKg, 0);
      expect(review.findings.single.metrics.single.totalVolume, 12);
    },
  );
}
