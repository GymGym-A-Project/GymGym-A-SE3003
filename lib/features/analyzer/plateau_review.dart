import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/exercise_catalog.dart';
import '../../data/models/exercise.dart';
import '../../data/models/workout_session.dart';
import '../../data/repositories/workout_session_providers.dart';
import '../history/exercise_progress.dart';
import 'plateau_advice.dart';
import 'plateau_rules.dart';

/// US-13 supplies this local-only decision. No model is allowed to set flags.
abstract interface class PlateauRuleEngine {
  Set<String> stalledExerciseIds(
    List<WorkoutSession> sessions, {
    required DateTime now,
  });
}

/// US-13 rules by default; tests may override with a fixture or null.
final plateauRuleEngineProvider = Provider<PlateauRuleEngine?>(
  (ref) => const AppPlateauRules(),
);

/// The same clock bounds the 30-day query, so both always agree on "now".
final plateauClockProvider = workoutClockProvider;

class PlateauFinding {
  PlateauFinding({
    required this.exercise,
    required Iterable<PlateauMetric> metrics,
    required Iterable<String> allowedExerciseIds,
  }) : metrics = List.unmodifiable(metrics),
       allowedExerciseIds = List.unmodifiable(allowedExerciseIds);
  final Exercise exercise;
  final List<PlateauMetric> metrics;
  final List<String> allowedExerciseIds;
}

class PlateauReview {
  PlateauReview({
    required this.engineAvailable,
    required this.sessionCount,
    required Iterable<PlateauFinding> findings,
  }) : findings = List.unmodifiable(findings);
  final bool engineAvailable;
  final int sessionCount;
  final List<PlateauFinding> findings;
}

/// History and rule processing stay local. Only numeric metrics leave the app.
PlateauReview buildPlateauReview({
  required List<WorkoutSession> sessions,
  required List<Exercise> catalog,
  required DateTime now,
  required PlateauRuleEngine? engine,
}) {
  final start = now.subtract(recentWorkoutWindow);
  final window =
      sessions
          .where(
            (s) =>
                s.finishedAt != null &&
                !s.startedAt.isBefore(start) &&
                !s.startedAt.isAfter(now) &&
                !s.finishedAt!.isAfter(now),
          )
          .toList()
        ..sort((a, b) {
          final time = a.startedAt.compareTo(b.startedAt);
          return time == 0 ? a.id.compareTo(b.id) : time;
        });
  final flags =
      engine?.stalledExerciseIds(List.unmodifiable(window), now: now) ??
      const <String>{};
  final current = window
      .expand((s) => s.exercises.map((e) => e.exerciseId))
      .toSet();
  final findings = <PlateauFinding>[];
  for (final exercise in catalog.where((e) => flags.contains(e.id))) {
    final entries = exerciseProgress(window, exercise.id).reversed.toList();
    if (entries.isEmpty) continue;
    final bodyweight = window
        .expand((s) => s.exercises)
        .where((e) => e.exerciseId == exercise.id)
        .expand((e) => e.sets)
        .every((s) => s.weightKg == 0);
    findings.add(
      PlateauFinding(
        exercise: exercise,
        metrics: [
          for (final entry in entries)
            PlateauMetric(
              maxWeightKg: entry.maxWeightKg,
              totalVolume: bodyweight
                  ? window
                        .firstWhere((s) => s.id == entry.sessionId)
                        .exercises
                        .firstWhere((e) => e.exerciseId == exercise.id)
                        .sets
                        .fold<double>(0, (sum, s) => sum + s.reps)
                  : entry.totalVolume,
            ),
        ],
        allowedExerciseIds: catalog
            .where(
              (e) =>
                  e.primaryMuscle == exercise.primaryMuscle &&
                  !current.contains(e.id),
            )
            .map((e) => e.id)
            .take(15),
      ),
    );
  }
  return PlateauReview(
    engineAvailable: engine != null,
    sessionCount: window.length,
    findings: findings,
  );
}

final plateauReviewProvider = FutureProvider.autoDispose<PlateauReview>((
  ref,
) async {
  final engine = ref.watch(plateauRuleEngineProvider);
  final now = ref.watch(plateauClockProvider)().toUtc();
  final sessions = await ref.watch(recentWorkoutSessionListProvider.future);
  final catalog = await ref.watch(exerciseCatalogProvider.future);
  return buildPlateauReview(
    sessions: sessions,
    catalog: catalog,
    now: now,
    engine: engine,
  );
});
