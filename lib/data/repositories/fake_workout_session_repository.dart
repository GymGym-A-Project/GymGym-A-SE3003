import 'dart:async';

import '../models/workout_session.dart';
import 'workout_session_repository.dart';

class FakeWorkoutSessionRepository implements WorkoutSessionRepository {
  FakeWorkoutSessionRepository({Iterable<WorkoutSession> sessions = const []}) {
    for (final session in sessions) {
      _sessions[session.id] = session;
    }
  }

  final Map<String, WorkoutSession> _sessions = {};
  final _failures = StreamController<WorkoutWriteFailure>.broadcast();

  @override
  Stream<WorkoutWriteFailure> get writeFailures => _failures.stream;

  @override
  void dispose() => unawaited(_failures.close());
  final Map<StreamController<List<WorkoutSession>>, DateTime?> _listeners = {};

  List<WorkoutSession> _snapshot(DateTime? since) {
    final sessions =
        _sessions.values
            .where((s) => since == null || !s.startedAt.isBefore(since))
            .toList()
          ..sort((a, b) {
            final time = b.startedAt.compareTo(a.startedAt);
            return time == 0 ? a.id.compareTo(b.id) : time;
          });
    return List.unmodifiable(sessions);
  }

  @override
  Stream<List<WorkoutSession>> watch({DateTime? since}) {
    late final StreamController<List<WorkoutSession>> controller;
    controller = StreamController<List<WorkoutSession>>(
      onListen: () {
        _listeners[controller] = since;
        controller.add(_snapshot(since));
      },
      onCancel: () {
        _listeners.remove(controller);
      },
    );
    return controller.stream;
  }

  void _publish() {
    for (final MapEntry(key: listener, value: since) in _listeners.entries) {
      listener.add(_snapshot(since));
    }
  }

  @override
  Future<WorkoutSession?> get(String id) async => _sessions[id];

  @override
  Future<List<WorkoutSession>> getCached({DateTime? since}) async =>
      _snapshot(since);

  @override
  Future<void> save(WorkoutSession session) async {
    _sessions[session.id] = session;
    _publish();
  }

  @override
  Future<void> delete(String id) async {
    if (_sessions.remove(id) != null) _publish();
  }
}
