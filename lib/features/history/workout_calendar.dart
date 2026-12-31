import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/gaps.dart';
import '../../core/theme/gym_colors.dart';
import '../../data/models/workout_session.dart';

/// The current time; tests override it to fix the initially shown month.
final calendarClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Completed workouts per local calendar day of [year]/[month], keyed by the
/// day of the month and in the order of [sessions]. A session belongs to the
/// day it started on.
Map<int, List<WorkoutSession>> workoutsByDay(
  Iterable<WorkoutSession> sessions,
  int year,
  int month,
) {
  final days = <int, List<WorkoutSession>>{};
  for (final session in sessions) {
    if (session.finishedAt == null) continue;
    final start = session.startedAt.toLocal();
    if (start.year != year || start.month != month) continue;
    days.putIfAbsent(start.day, () => []).add(session);
  }
  return days;
}

/// Month grid (Monday first) that highlights every day with a completed
/// workout. The arrows move one month back or forward; tapping a highlighted
/// day passes its workouts to [onDayTap].
class WorkoutCalendar extends ConsumerStatefulWidget {
  const WorkoutCalendar(this.sessions, {super.key, required this.onDayTap});

  final List<WorkoutSession> sessions;
  final ValueChanged<List<WorkoutSession>> onDayTap;

  @override
  ConsumerState<WorkoutCalendar> createState() => _WorkoutCalendarState();
}

class _WorkoutCalendarState extends ConsumerState<WorkoutCalendar> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = ref.read(calendarClockProvider)();
    _month = DateTime(now.year, now.month);
  }

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final colors = GymColors.of(context);
    final theme = Theme.of(context);
    final days = workoutsByDay(widget.sessions, _month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = DateTime(_month.year, _month.month).weekday - 1;
    final monthName = '${_monthNames[_month.month - 1]} ${_month.year}';
    final workoutDays = days.length;

    return ListView(
      padding: const EdgeInsets.all(Gap.screen),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => _shift(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                monthName,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Gap.vS,
        Row(
          children: [
            for (final day in _weekdays)
              Expanded(
                child: Text(
                  day,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ),
          ],
        ),
        Gap.vS,
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < leading; i++) const SizedBox.shrink(),
            for (var day = 1; day <= daysInMonth; day++)
              _DayCell(
                key: ValueKey('calendar-day-$day'),
                day: day,
                workouts: days[day]?.length ?? 0,
                label: '$day ${_monthNames[_month.month - 1]} ${_month.year}',
                onTap: switch (days[day]) {
                  final workouts? => () => widget.onDayTap(workouts),
                  null => null,
                },
              ),
          ],
        ),
        Gap.vM,
        Text(
          workoutDays == 1
              ? '1 workout day this month'
              : '$workoutDays workout days this month',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.workouts,
    required this.label,
    required this.onTap,
  });

  final int day;
  final int workouts;
  final String label;

  /// Null on a day without workouts.
  final VoidCallback? onTap;

  bool get highlighted => workouts > 0;

  @override
  Widget build(BuildContext context) {
    final colors = GymColors.of(context);
    final semantics = switch (workouts) {
      0 => label,
      1 => '$label, 1 workout',
      _ => '$label, $workouts workouts',
    };
    return Semantics(
      label: semantics,
      button: highlighted,
      onTap: onTap,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(Gap.xs),
        child: Material(
          shape: const CircleBorder(),
          color: highlighted ? colors.kor : Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: Text(
                '$day',
                style: TextStyle(
                  color: highlighted ? colors.onKor : colors.text,
                  fontWeight: highlighted ? FontWeight.w700 : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
