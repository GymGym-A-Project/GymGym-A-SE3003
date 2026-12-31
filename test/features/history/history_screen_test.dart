import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgym_a/core/router.dart';
import 'package:gymgym_a/data/models/routine.dart';
import 'package:gymgym_a/data/models/routine_item.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/data/repositories/fake_routine_repository.dart';
import 'package:gymgym_a/data/repositories/fake_workout_session_repository.dart';
import 'package:gymgym_a/data/repositories/workout_session_providers.dart';
import 'package:gymgym_a/features/history/exercise_history_screen.dart';
import 'package:gymgym_a/features/history/workout_calendar.dart';

import '../../helpers/routine_app.dart';

// Fake exercise ids: 1 Bench Press, 2 Lat Pulldown, 3 Barbell Squat.
WorkoutSession _session(
  String id,
  int day,
  Map<String, List<SetEntry>> sets, {
  String routineId = 'push',
  bool finished = true,
}) => WorkoutSession(
  id: id,
  routineId: routineId,
  startedAt: DateTime(2026, 11, day, 18),
  finishedAt: finished ? DateTime(2026, 11, day, 19, 5) : null,
  exercises: [
    for (final MapEntry(:key, :value) in sets.entries)
      WorkoutExercise(exerciseId: key, sets: value),
  ],
);

SetEntry _set(double weightKg, int reps) =>
    SetEntry(weightKg: weightKg, reps: reps);

final _sessions = [
  _session('w1', 3, {
    '1': [_set(60, 8), _set(62.5, 6)],
    '2': [_set(50, 10)],
  }),
  _session('w2', 10, {
    '1': [_set(65, 5)],
    '3': [_set(100, 5), _set(100, 5)],
  }, routineId: 'deleted'),
  _session('running', 12, {
    '1': [_set(90, 1)],
  }, finished: false),
];

final _now = DateTime(2026, 11, 20, 12);

Future<void> _pumpHistory(
  WidgetTester tester, {
  List<WorkoutSession> sessions = const [],
  String location = AppRoutes.history,
  FakeWorkoutSessionRepository? sessionRepository,
}) => pumpRoutineApp(
  tester,
  location: location,
  repository: FakeRoutineRepository(
    routines: [
      Routine(
        id: 'push',
        name: 'Push day',
        order: 0,
        items: [RoutineItem(exerciseId: '1', targetSets: 3)],
        source: 'custom',
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    ],
  ),
  overrides: [
    workoutSessionRepositoryProvider.overrideWithValue(
      sessionRepository ?? FakeWorkoutSessionRepository(sessions: sessions),
    ),
    workoutClockProvider.overrideWithValue(() => _now),
    calendarClockProvider.overrideWithValue(() => _now),
  ],
);

final _oldSession = WorkoutSession(
  id: 'old',
  routineId: 'push',
  startedAt: DateTime(2026, 10, 5, 18),
  finishedAt: DateTime(2026, 10, 5, 19),
  exercises: [
    WorkoutExercise(exerciseId: '2', sets: [_set(50, 10)]),
  ],
);

/// Remembers the lower date bound of every live query.
class _RecordingRepository extends FakeWorkoutSessionRepository {
  _RecordingRepository(List<WorkoutSession> sessions)
    : super(sessions: sessions);

  final watched = <DateTime?>[];

  @override
  Stream<List<WorkoutSession>> watch({DateTime? since}) {
    watched.add(since);
    return super.watch(since: since);
  }
}

void main() {
  testWidgets('shows an empty state without completed workouts', (
    tester,
  ) async {
    await _pumpHistory(
      tester,
      sessions: [
        _session('running', 12, {
          '1': [_set(90, 1)],
        }, finished: false),
      ],
    );

    expect(
      find.text('No completed workouts in the last 30 days'),
      findsOneWidget,
    );
  });

  testWidgets('lists completed sessions newest first, without unfinished '
      'ones', (tester) async {
    await _pumpHistory(tester, sessions: _sessions);

    expect(find.text('12 Nov 2026'), findsNothing);
    final newer = tester.getTopLeft(find.text('10 Nov 2026'));
    final older = tester.getTopLeft(find.text('3 Nov 2026'));
    expect(newer.dy, lessThan(older.dy));

    expect(find.text('Push day · 2 exercises · 1,355 kg'), findsOneWidget);
    // The routine of w2 was deleted, so a generic title stands in.
    expect(find.text('Workout · 2 exercises · 1,325 kg'), findsOneWidget);
  });

  testWidgets('tapping a session shows its exercises, sets and volume', (
    tester,
  ) async {
    await _pumpHistory(tester, sessions: _sessions);
    expect(find.text('Set 1: 60 kg × 8'), findsNothing);

    await tester.tap(find.text('3 Nov 2026'));
    await tester.pumpAndSettle();

    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('Set 1: 60 kg × 8'), findsOneWidget);
    expect(find.text('Set 2: 62.5 kg × 6'), findsOneWidget);
    expect(find.text('Volume: 855 kg'), findsOneWidget);
    expect(find.text('Lat Pulldown'), findsOneWidget);
    expect(find.text('Set 1: 50 kg × 10'), findsOneWidget);
    expect(find.text('Total volume: 1,355 kg'), findsOneWidget);
    expect(find.text('Duration: 1 h 05 min'), findsOneWidget);
  });

  testWidgets('a session saved later appears without a restart', (
    tester,
  ) async {
    final repository = FakeWorkoutSessionRepository();
    await _pumpHistory(tester, sessionRepository: repository);
    expect(
      find.text('No completed workouts in the last 30 days'),
      findsOneWidget,
    );

    await repository.save(
      _session('w1', 3, {
        '1': [_set(60, 8)],
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 Nov 2026'), findsOneWidget);
  });

  testWidgets('the by-exercise tab lists performed exercises and opens one', (
    tester,
  ) async {
    await _pumpHistory(tester, sessions: _sessions);

    await tester.tap(find.text('By exercise'));
    await tester.pumpAndSettle();

    final bench = tester.getTopLeft(find.text('Bench Press'));
    final squat = tester.getTopLeft(find.text('Barbell Squat'));
    final pulldown = tester.getTopLeft(find.text('Lat Pulldown'));
    // Most recently performed first; the unfinished session does not count.
    expect(bench.dy, lessThan(squat.dy));
    expect(squat.dy, lessThan(pulldown.dy));
    expect(find.text('2 sessions'), findsOneWidget);

    await tester.tap(find.text('Bench Press'));
    await tester.pumpAndSettle();

    expect(find.byType(ExerciseHistoryScreen), findsOneWidget);
  });

  testWidgets('the calendar tab highlights the completed workout days', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpHistory(tester, sessions: _sessions);

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('3 November 2026, 1 workout'), findsOneWidget);
    expect(
      find.bySemanticsLabel('10 November 2026, 1 workout'),
      findsOneWidget,
    );
    // The unfinished workout on the 12th is not a workout day.
    expect(find.bySemanticsLabel('12 November 2026'), findsOneWidget);
    expect(find.text('2 workout days this month'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('older workouts appear only in the calendar, which alone reads '
      'the whole history', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = _RecordingRepository([
      _oldSession,
      _session('w2', 10, {
        '1': [_set(65, 5)],
      }),
    ]);
    await _pumpHistory(tester, sessionRepository: repository);

    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('10 Nov 2026'), findsOneWidget);
    expect(find.text('5 Oct 2026'), findsNothing);
    expect(repository.watched, [
      _now.toUtc().subtract(const Duration(days: 30)),
    ]);

    await tester.tap(find.text('By exercise'));
    await tester.pumpAndSettle();
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('Lat Pulldown'), findsNothing);

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(repository.watched, contains(null));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('5 October 2026, 1 workout'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the calendar stays reachable without recent workouts', (
    tester,
  ) async {
    await _pumpHistory(tester, sessions: [_oldSession]);
    expect(
      find.text('No completed workouts in the last 30 days'),
      findsOneWidget,
    );

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();

    expect(find.byType(WorkoutCalendar), findsOneWidget);
  });

  group('tapping a calendar day', () {
    Future<void> openCalendar(
      WidgetTester tester,
      List<WorkoutSession> sessions,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 900);
      addTearDown(tester.view.reset);
      await _pumpHistory(tester, sessions: sessions);
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
    }

    Finder inSheet(Finder finder) =>
        find.descendant(of: find.byType(BottomSheet), matching: finder);

    testWidgets('opens the sets of a workout older than 30 days', (
      tester,
    ) async {
      await openCalendar(tester, [_oldSession]);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('calendar-day-5')));
      await tester.pumpAndSettle();

      expect(inSheet(find.text('5 Oct 2026')), findsOneWidget);
      expect(inSheet(find.text('Lat Pulldown')), findsOneWidget);
      expect(inSheet(find.text('Set 1: 50 kg × 10')), findsOneWidget);
      expect(inSheet(find.text('Duration: 1 h 00 min')), findsOneWidget);
    });

    testWidgets('lists every workout of that day and no other', (tester) async {
      final evening = WorkoutSession(
        id: 'evening',
        routineId: 'push',
        startedAt: DateTime(2026, 11, 3, 20, 30),
        finishedAt: DateTime(2026, 11, 3, 21),
        exercises: [
          WorkoutExercise(exerciseId: '2', sets: [_set(50, 10)]),
        ],
      );
      await openCalendar(tester, [evening, ..._sessions]);
      await tester.tap(find.byKey(const ValueKey('calendar-day-3')));
      await tester.pumpAndSettle();

      expect(inSheet(find.byType(ExpansionTile)), findsNWidgets(2));
      expect(inSheet(find.text('8:30 PM')), findsOneWidget);
      expect(inSheet(find.text('6:00 PM')), findsOneWidget);

      // Several workouts start collapsed; each one opens its own sets.
      expect(inSheet(find.text('Set 1: 60 kg × 8')), findsNothing);
      await tester.tap(inSheet(find.text('6:00 PM')));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('Set 1: 60 kg × 8')), findsOneWidget);
    });

    testWidgets('does nothing without a completed workout', (tester) async {
      await openCalendar(tester, _sessions);
      // An empty day and the day of the unfinished workout.
      for (final day in [4, 12]) {
        await tester.tap(find.byKey(ValueKey('calendar-day-$day')));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
      }
    });

    testWidgets('is offered to screen readers on workout days only', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openCalendar(tester, _sessions);

      expect(
        tester.getSemantics(
          find.bySemanticsLabel('3 November 2026, 1 workout'),
        ),
        isSemantics(isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('4 November 2026')),
        isSemantics(isButton: false, hasTapAction: false),
      );
      semantics.dispose();
    });
  });

  testWidgets('exercise history leaves out sets older than 30 days', (
    tester,
  ) async {
    await _pumpHistory(
      tester,
      sessions: [_oldSession],
      location: AppRoutes.exerciseHistory('2'),
    );

    expect(find.text('No sets logged in the last 30 days'), findsOneWidget);
  });

  testWidgets('exercise history shows date-by-date max weight, best set and '
      'volume', (tester) async {
    await _pumpHistory(
      tester,
      sessions: _sessions,
      location: AppRoutes.exerciseHistory('1'),
    );

    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Bench Press'),
      ),
      findsOneWidget,
    );
    expect(find.text('Top weight (30 days): 65 kg'), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);

    final newer = find.byKey(const ValueKey('entry-w2'));
    final older = find.byKey(const ValueKey('entry-w1'));
    expect(tester.getTopLeft(newer).dy, lessThan(tester.getTopLeft(older).dy));
    expect(
      find.descendant(
        of: newer,
        matching: find.text('Best set 65 kg × 5 · 1 set · Volume 325 kg'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: older,
        matching: find.text('Best set 62.5 kg × 6 · 2 sets · Volume 855 kg'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: older, matching: find.text('62.5 kg')),
      findsOneWidget,
    );
    expect(find.text('90 kg'), findsNothing);
  });

  testWidgets('exercise history of an unperformed exercise is empty', (
    tester,
  ) async {
    await _pumpHistory(
      tester,
      sessions: _sessions,
      location: AppRoutes.exerciseHistory('99'),
    );

    expect(find.text('No sets logged in the last 30 days'), findsOneWidget);
    expect(find.text('Exercise history'), findsOneWidget);
  });
}
