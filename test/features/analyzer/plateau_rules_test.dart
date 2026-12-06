import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/features/analyzer/plateau_review.dart';
import 'package:gymgym_a/features/analyzer/plateau_rules.dart';

final now = DateTime.utc(2026, 12, 6, 12);

/// One set group: [weightKg] × each value in [reps].
typedef Sets = (double weightKg, List<int> reps);

WorkoutSession session(
  String id,
  int daysAgo,
  Map<String, Sets> exercises, {
  bool finished = true,
}) {
  final start = now.subtract(Duration(days: daysAgo));
  return WorkoutSession(
    id: id,
    routineId: 'routine',
    startedAt: start,
    finishedAt: finished ? start.add(const Duration(minutes: 45)) : null,
    exercises: [
      for (final entry in exercises.entries)
        WorkoutExercise(
          exerciseId: entry.key,
          sets: [
            for (final reps in entry.value.$2)
              SetEntry(weightKg: entry.value.$1, reps: reps),
          ],
        ),
    ],
  );
}

/// Sessions for exercise `0025`, one per item, oldest first, three days apart.
List<WorkoutSession> series(List<Sets> sessions) => [
  for (var i = 0; i < sessions.length; i++)
    session('s$i', 3 * (sessions.length - i), {'0025': sessions[i]}),
];

Set<String> flags(List<WorkoutSession> sessions) =>
    const AppPlateauRules().stalledExerciseIds(sessions, now: now);

void main() {
  group('QA-WP07-01 synthetic 30-day datasets', () {
    test('TC-P01 linear weight progression is not a plateau', () {
      final log = series([
        (60, [8, 8, 8]),
        (62.5, [8, 8, 8]),
        (65, [8, 8, 8]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('TC-P02 volume progression at constant weight is not a plateau', () {
      final log = series([
        (80, [8, 8, 8]),
        (80, [9, 9, 8]),
        (80, [10, 10, 9]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('TC-P03 flat three-session stagnation is a plateau', () {
      final log = series([
        (80, [8, 8, 8]),
        (80, [8, 8, 8]),
        (80, [8, 8, 8]),
      ]);
      expect(flags(log), {'0025'});
    });

    test('TC-P04 four-session regression is a plateau', () {
      final log = series([
        (100, [5, 5, 5]),
        (95, [5, 5, 5]),
        (95, [5, 5, 5]),
        (95, [5, 5, 5]),
      ]);
      expect(flags(log), {'0025'});
    });

    test('TC-P05 fewer than three sessions is not a plateau', () {
      final log = series([
        (50, [10, 10, 10]),
        (50, [10, 10, 10]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('TC-P06 sessions older than 30 days are excluded', () {
      final log = [
        session('old1', 45, {
          '0025': (80, [8, 8, 8]),
        }),
        session('old2', 35, {
          '0025': (80, [8, 8, 8]),
        }),
        session('new1', 6, {
          '0025': (80, [8, 8, 8]),
        }),
        session('new2', 3, {
          '0025': (80, [8, 8, 8]),
        }),
      ];
      expect(flags(log), isEmpty);
    });

    test('TC-P07 deload followed by a new peak is not a plateau', () {
      final log = series([
        (90, [8, 8, 8]),
        (70, [8, 8, 8]),
        (92.5, [8, 8, 8]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('TC-P08 heavier top sets with lower volume is not a plateau', () {
      final log = series([
        (80, [10, 10, 10]),
        (82.5, [8, 8, 8]),
        (85, [6, 6, 6]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('TC-P09 bodyweight stagnation is a plateau (D-4: reps as volume)', () {
      final log = series([
        (0, [12, 12, 12]),
        (0, [12, 12, 12]),
        (0, [11, 11, 11]),
      ]);
      expect(flags(log), {'0025'});
    });

    test('TC-P09b bodyweight reps growth is not a plateau (D-4)', () {
      final log = series([
        (0, [12, 12, 12]),
        (0, [13, 13, 13]),
        (0, [15, 15, 15]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('TC-P10 each exercise is evaluated independently', () {
      final log = [
        session('a', 9, {
          '0025': (80, [8, 8, 8]),
          '0033': (60, [8, 8, 8]),
        }),
        session('b', 6, {
          '0025': (80, [8, 8, 8]),
          '0033': (62.5, [8, 8, 8]),
        }),
        session('c', 3, {
          '0025': (80, [8, 8, 8]),
          '0033': (65, [8, 8, 8]),
        }),
      ];
      expect(flags(log), {'0025'});
    });
  });

  group('rule details', () {
    test('a stall after earlier progress is flagged', () {
      final log = series([
        (60, [8, 8, 8]),
        (65, [8, 8, 8]),
        (70, [8, 8, 8]),
        (70, [8, 8, 8]),
        (70, [8, 8, 8]),
      ]);
      expect(flags(log), {'0025'});
    });

    test('only two sessions since the last peak is not yet a plateau', () {
      final log = series([
        (80, [8, 8, 8]),
        (80, [8, 8, 8]),
        (80, [8, 8, 8]),
        (85, [8, 8, 8]),
        (85, [8, 8, 8]),
      ]);
      expect(flags(log), isEmpty);
    });

    test('unfinished sessions and future sessions are ignored', () {
      final log = [
        ...series([
          (80, [8, 8, 8]),
          (80, [8, 8, 8]),
        ]),
        session('draft', 1, {
          '0025': (80, [8, 8, 8]),
        }, finished: false),
        session('future', -2, {
          '0025': (80, [8, 8, 8]),
        }),
      ];
      expect(flags(log), isEmpty);
    });

    test('input order does not change the result', () {
      final log = series([
        (60, [8, 8, 8]),
        (62.5, [8, 8, 8]),
        (65, [8, 8, 8]),
      ]);
      expect(flags(log.reversed.toList()), isEmpty);
    });

    test('an exercise logged without sets is skipped', () {
      final log = [
        for (var i = 0; i < 3; i++)
          WorkoutSession(
            id: 'e$i',
            routineId: 'routine',
            startedAt: now.subtract(Duration(days: 3 * (3 - i))),
            finishedAt: now.subtract(Duration(days: 3 * (3 - i) - 1)),
            exercises: [WorkoutExercise(exerciseId: '0025', sets: const [])],
          ),
      ];
      expect(flags(log), isEmpty);
    });

    test('no history yields no flags', () {
      expect(flags(const []), isEmpty);
    });
  });

  test('the app uses the US-13 rules by default', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(plateauRuleEngineProvider), isA<AppPlateauRules>());
  });
}
