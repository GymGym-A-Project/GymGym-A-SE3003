import '../../data/models/workout_session.dart';
import 'plateau_review.dart';

/// US-13: deterministic, local-only 30-day plateau detection.
///
/// For each exercise, the completed sessions of the last 30 days are read
/// oldest first. A session improves when it beats the best max weight or the
/// best total volume seen so far. An exercise is stalled when the last
/// improvement (or the first session) is followed by at least two sessions
/// without one, i.e. three or more sessions with no gain in either metric.
///
/// Volume is Σ(kg × reps). Under PO decision D-4, an exercise whose sets in
/// the window all have 0 kg uses total reps as its volume instead.
class AppPlateauRules implements PlateauRuleEngine {
  const AppPlateauRules();

  static const window = Duration(days: 30);
  static const minStalledSessions = 3;

  @override
  Set<String> stalledExerciseIds(
    List<WorkoutSession> sessions, {
    required DateTime now,
  }) {
    final start = now.subtract(window);
    final completed =
        sessions
            .where(
              (s) =>
                  s.finishedAt != null &&
                  !s.startedAt.isBefore(start) &&
                  !s.startedAt.isAfter(now),
            )
            .toList()
          ..sort((a, b) {
            final time = a.startedAt.compareTo(b.startedAt);
            return time == 0 ? a.id.compareTo(b.id) : time;
          });

    final byExercise = <String, List<WorkoutExercise>>{};
    for (final session in completed) {
      for (final exercise in session.exercises) {
        if (exercise.sets.isEmpty) continue;
        byExercise.putIfAbsent(exercise.exerciseId, () => []).add(exercise);
      }
    }

    return {
      for (final entry in byExercise.entries)
        if (_isStalled(entry.value)) entry.key,
    };
  }

  static bool _isStalled(List<WorkoutExercise> history) {
    if (history.length < minStalledSessions) return false;
    final bodyweight = history.every(
      (e) => e.sets.every((s) => s.weightKg == 0),
    );
    var bestWeight = double.negativeInfinity;
    var bestVolume = double.negativeInfinity;
    var sinceImprovement = 0;
    for (final exercise in history) {
      final weight = exercise.sets
          .map((s) => s.weightKg)
          .reduce((a, b) => a > b ? a : b);
      final volume = bodyweight
          ? exercise.sets.fold<double>(0, (sum, s) => sum + s.reps)
          : exercise.totalVolume;
      if (weight > bestWeight || volume > bestVolume) {
        sinceImprovement = 1;
      } else {
        sinceImprovement++;
      }
      if (weight > bestWeight) bestWeight = weight;
      if (volume > bestVolume) bestVolume = volume;
    }
    return sinceImprovement >= minStalledSessions;
  }
}
