import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/exercise_catalog.dart';
import '../../data/models/workout_session.dart';
import '../../data/repositories/routine_providers.dart';
import '../../data/repositories/workout_session_providers.dart';
import 'exercise_progress.dart';
import 'history_format.dart';
import 'recent_window_label.dart';
import 'workout_calendar.dart';
import '../../core/widgets/sign_out_button.dart';

/// Completed workouts of the last 30 days, newest first, the exercises performed
/// in them, and a calendar of the whole history.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('History'),
          actions: const [SignOutButton()],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Sessions'),
              Tab(text: 'By exercise'),
              Tab(text: 'Calendar'),
            ],
          ),
        ),
        // Tabs are built when first shown, so the whole history is only read
        // once the calendar is opened.
        body: const TabBarView(
          children: [
            _RecentTab(_SessionList.new),
            _RecentTab(_ExerciseList.new),
            _CalendarTab(),
          ],
        ),
      ),
    );
  }
}

class _RecentTab extends ConsumerWidget {
  const _RecentTab(this.builder);

  final Widget Function(List<WorkoutSession> sessions) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(recentWorkoutHistoryProvider)
      .when(
        data: (sessions) => sessions.isEmpty
            ? const Center(
                child: Text('No completed workouts in the last 30 days'),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const RecentWindowLabel(),
                  Expanded(child: builder(sessions)),
                ],
              ),
        loading: _loading,
        error: _error,
      );
}

/// Previous months stay available, so this tab needs every session.
class _CalendarTab extends ConsumerWidget {
  const _CalendarTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(workoutHistoryProvider)
      .when(
        data: (sessions) => sessions.isEmpty
            ? const Center(child: Text('No completed workouts yet'))
            : WorkoutCalendar(
                sessions,
                onDayTap: (workouts) => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (_) => _DayWorkouts(workouts),
                ),
              ),
        loading: _loading,
        error: _error,
      );
}

Widget _loading() => const Center(child: CircularProgressIndicator());

Widget _error(Object error, StackTrace _) =>
    Center(child: Text('Could not load: $error'));

/// Exercise names from the catalog; an id stays readable while it loads.
Map<String, String> _exerciseNames(WidgetRef ref) => {
  for (final exercise in ref.watch(exerciseCatalogProvider).value ?? [])
    exercise.id: exercise.name,
};

/// Routine names by id; a deleted routine is missing.
Map<String, String> _routineNames(WidgetRef ref) => {
  for (final routine in ref.watch(routineListProvider).value ?? [])
    routine.id: routine.name,
};

/// Every workout of one calendar day. A single workout starts expanded.
class _DayWorkouts extends ConsumerWidget {
  const _DayWorkouts(this.sessions);

  final List<WorkoutSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = _exerciseNames(ref);
    final routines = _routineNames(ref);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Semantics(
            header: true,
            child: Text(
              formatDay(sessions.first.startedAt),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final session in sessions)
                _SessionTile(
                  session,
                  title: TimeOfDay.fromDateTime(session.startedAt.toLocal())
                      .format(context),
                  routineName: routines[session.routineId],
                  exerciseNames: names,
                  initiallyExpanded: sessions.length == 1,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SessionList extends ConsumerWidget {
  const _SessionList(this.sessions);

  final List<WorkoutSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = _exerciseNames(ref);
    final routines = _routineNames(ref);
    return ListView.builder(
      itemCount: sessions.length,
      itemBuilder: (context, index) {
        final session = sessions[index];
        return _SessionTile(
          session,
          title: formatDay(session.startedAt),
          routineName: routines[session.routineId],
          exerciseNames: names,
          key: ValueKey('session-${session.id}'),
        );
      },
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile(
    this.session, {
    super.key,
    required this.title,
    required this.routineName,
    required this.exerciseNames,
    this.initiallyExpanded = false,
  });

  final WorkoutSession session;
  final String title;

  /// Null once the routine has been deleted.
  final String? routineName;
  final Map<String, String> exerciseNames;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final count = session.exercises.length;
    final duration = session.finishedAt!.difference(session.startedAt);
    final theme = Theme.of(context);
    return ExpansionTile(
      initiallyExpanded: initiallyExpanded,
      title: Text(title),
      subtitle: Text(
        [
          routineName ?? 'Workout',
          count == 1 ? '1 exercise' : '$count exercises',
          formatKg(session.totalVolume),
        ].join(' · '),
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        for (final exercise in session.exercises) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              exerciseNames[exercise.exerciseId] ?? 'Unknown exercise',
              style: theme.textTheme.titleSmall,
            ),
          ),
          for (final (index, set) in exercise.sets.indexed)
            Text('Set ${index + 1}: ${formatSet(set.weightKg, set.reps)}'),
          if (exercise.sets.isEmpty) const Text('No sets logged'),
          Text(
            'Volume: ${formatKg(exercise.totalVolume)}',
            style: theme.textTheme.bodySmall,
          ),
        ],
        const Divider(height: 24),
        Text(
          'Total volume: ${formatKg(session.totalVolume)}',
          style: theme.textTheme.titleSmall,
        ),
        Text('Duration: ${formatDuration(duration)}'),
      ],
    );
  }
}

class _ExerciseList extends ConsumerWidget {
  const _ExerciseList(this.sessions);

  final List<WorkoutSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = _exerciseNames(ref);
    final ids = performedExerciseIds(sessions);
    return ListView.builder(
      itemCount: ids.length,
      itemBuilder: (context, index) {
        final id = ids[index];
        final times = exerciseProgress(sessions, id).length;
        return ListTile(
          title: Text(names[id] ?? 'Unknown exercise'),
          subtitle: Text(times == 1 ? '1 session' : '$times sessions'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(AppRoutes.exerciseHistory(id)),
        );
      },
    );
  }
}
