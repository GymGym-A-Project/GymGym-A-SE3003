import '../models/workout_session.dart';

enum WorkoutWriteOperation { save, delete }

class WorkoutWriteFailure {
  const WorkoutWriteFailure(this.operation, this.sessionId);
  final WorkoutWriteOperation operation;
  final String sessionId;
}

/// One user's workout sessions; implementations receive the user at creation.
/// Sets are saved atomically with their parent session, preserving set order.
abstract interface class WorkoutSessionRepository {
  /// Server rejections arrive after an optimistic local write has completed.
  Stream<WorkoutWriteFailure> get writeFailures;
  void dispose();

  /// Current snapshot followed by updates, newest startedAt first, then id.
  ///
  /// With [since], only sessions started at or after that moment are read.
  Stream<List<WorkoutSession>> watch({DateTime? since});

  /// Device cache only; must not wait for a network request. [since] limits the
  /// read as in [watch].
  Future<List<WorkoutSession>> getCached({DateTime? since});

  /// Returns null when the session does not exist in this scope.
  ///
  /// Throws when the store cannot tell, for example when the device is offline
  /// and the session is not cached.
  Future<WorkoutSession?> get(String id);
  Future<void> save(WorkoutSession session);
  Future<void> delete(String id);
}
