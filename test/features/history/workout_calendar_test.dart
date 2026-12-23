import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/features/history/workout_calendar.dart';

WorkoutSession _session(String id, DateTime start, {bool finished = true}) =>
    WorkoutSession(
      id: id,
      routineId: 'push',
      startedAt: start,
      finishedAt: finished ? start.add(const Duration(hours: 1)) : null,
      exercises: [
        WorkoutExercise(
          exerciseId: '1',
          sets: [SetEntry(weightKg: 60, reps: 8)],
        ),
      ],
    );

// November 2026 starts on a Sunday and has 30 days.
final _sessions = [
  _session('first', DateTime(2026, 11, 1, 9)),
  _session('morning', DateTime(2026, 11, 15, 8)),
  _session('evening', DateTime(2026, 11, 15, 19)),
  _session('last', DateTime(2026, 11, 30, 21)),
  _session('running', DateTime(2026, 11, 20, 18), finished: false),
  _session('october', DateTime(2026, 10, 31, 23, 30)),
  _session('december', DateTime(2026, 12, 1, 0, 10)),
];

Future<void> _pumpCalendar(
  WidgetTester tester,
  List<WorkoutSession> sessions, {
  required DateTime now,
}) async {
  // A portrait phone, so the whole month and its summary are on screen.
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 1200);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [calendarClockProvider.overrideWithValue(() => now)],
      child: MaterialApp(
        home: Scaffold(body: WorkoutCalendar(sessions, onDayTap: (_) {})),
      ),
    ),
  );
}

void main() {
  group('workoutsByDay', () {
    Map<int, List<String>> idsByDay(
      List<WorkoutSession> sessions,
      int year,
      int month,
    ) => workoutsByDay(
      sessions,
      year,
      month,
    ).map((day, workouts) => MapEntry(day, [for (final w in workouts) w.id]));

    test('groups completed workouts per day, including the first and last '
        'day and days with several workouts', () {
      expect(idsByDay(_sessions, 2026, 11), {
        1: ['first'],
        15: ['morning', 'evening'],
        30: ['last'],
      });
    });

    test('ignores unfinished workouts and other months', () {
      final days = idsByDay(_sessions, 2026, 11);
      expect(days.containsKey(20), isFalse);
      expect(idsByDay(_sessions, 2026, 10), {
        31: ['october'],
      });
      expect(idsByDay(_sessions, 2026, 12), {
        1: ['december'],
      });
      expect(idsByDay(_sessions, 2025, 11), isEmpty);
    });

    test('uses the local day a UTC timestamp falls on', () {
      final local = DateTime(2026, 11, 30, 23, 30);
      final days = idsByDay([_session('utc', local.toUtc())], 2026, 11);
      expect(days, {
        30: ['utc'],
      });
    });
  });

  testWidgets('highlights every workout day of the selected month', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpCalendar(tester, _sessions, now: DateTime(2026, 11, 18));

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('1 November 2026, 1 workout'), findsOneWidget);
    expect(
      find.bySemanticsLabel('15 November 2026, 2 workouts'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('30 November 2026, 1 workout'),
      findsOneWidget,
    );
    // The unfinished workout and an empty day stay plain.
    expect(find.bySemanticsLabel('20 November 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('2 November 2026'), findsOneWidget);
    expect(find.text('3 workout days this month'), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-day-31')), findsNothing);

    // Monday-first grid: the 1st (a Sunday) ends the first row.
    final first = tester.getCenter(
      find.byKey(const ValueKey('calendar-day-1')),
    );
    final second = tester.getCenter(
      find.byKey(const ValueKey('calendar-day-2')),
    );
    expect(second.dy, greaterThan(first.dy));
    expect(second.dx, lessThan(first.dx));
    semantics.dispose();
  });

  testWidgets('the arrows switch months and their workout days', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpCalendar(tester, _sessions, now: DateTime(2026, 11, 18));

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('31 October 2026, 1 workout'), findsOneWidget);
    expect(find.text('1 workout day this month'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('1 December 2026, 1 workout'), findsOneWidget);

    // Crossing the year boundary.
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('0 workout days this month'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a leap-year February shows 29 days', (tester) async {
    await _pumpCalendar(tester, const [], now: DateTime(2028, 2, 10));

    expect(find.text('February 2028'), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-day-29')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-day-30')), findsNothing);
  });
}
