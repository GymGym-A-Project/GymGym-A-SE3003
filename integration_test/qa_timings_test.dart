import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:gymgym_a/core/firebase_bootstrap.dart';
import 'package:gymgym_a/data/exercise_catalog.dart';
import 'package:gymgym_a/data/models/set_entry.dart';
import 'package:gymgym_a/data/models/workout_session.dart';
import 'package:gymgym_a/data/repositories/firestore_workout_session_repository.dart';
import 'package:gymgym_a/firebase_options.dart';

/// Native timing evidence for QA-WP01-06 and QA-WP06-04.
///
/// Run in profile mode against local emulators only (see
/// docs/qa-test-checklist.md). Each case takes ten samples and logs the
/// median before it checks the target, so a miss is still recorded.
Future<void> _initializeLocalTest() async {
  expect(const bool.fromEnvironment('USE_FIREBASE_EMULATORS'), isTrue);
  expect(kReleaseMode, isFalse);
  if (!kProfileMode) {
    await initializeFirebase();
    return;
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  const configured = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
  const host = configured == '' ? '10.0.2.2' : configured;
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );
  FirebaseFirestore.instance.useFirestoreEmulator(
    host,
    8080,
    automaticHostMapping: false,
  );
  await FirebaseAuth.instance.useAuthEmulator(
    host,
    9099,
    automaticHostMapping: false,
  );
}

double _medianUs(List<int> samples) {
  final sorted = [...samples]..sort();
  return (sorted[4] + sorted[5]) / 2;
}

String get _mode => kProfileMode ? 'profile' : 'debug';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('QA-WP01-06 catalog load from the asset bundle', (tester) async {
    final samples = <int>[];
    for (var run = 0; run < 10; run++) {
      // Drop the cached string so every sample reads and parses the asset.
      rootBundle.evict(exerciseCatalogAsset);
      final timer = Stopwatch()..start();
      final catalog = await const ExerciseCatalog().load();
      timer.stop();
      expect(catalog, hasLength(152));
      samples.add(timer.elapsedMicroseconds);
    }
    final median = _medianUs(samples);
    debugPrint(
      'QA_WP01_06_TIMING mode=$_mode exercises=152 medianUs=$median '
      'samplesUs=$samples',
    );
    expect(median, lessThan(100000));
  });

  testWidgets('QA-WP06-04 30-day history query from the local cache', (
    tester,
  ) async {
    await _initializeLocalTest();
    final db = FirebaseFirestore.instance;
    final auth = FirebaseAuth.instance;
    expect(db.settings.host, endsWith(':8080'));
    await auth.createUserWithEmailAndPassword(
      email: 'timing-${DateTime.now().microsecondsSinceEpoch}@example.com',
      password: 'GymGym-test-123!',
    );
    final repository = FirestoreWorkoutSessionRepository(
      db,
      auth.currentUser!.uid,
    );
    final now = DateTime.now().toUtc();
    // 60 sessions, one per day: 30 fall inside the 30-day window.
    for (var i = 0; i < 60; i++) {
      final start = now
          .subtract(Duration(days: 60 - i))
          .add(const Duration(hours: 1));
      await repository.save(
        WorkoutSession(
          id: 'timing-$i',
          routineId: 'timing',
          startedAt: start,
          finishedAt: start.add(const Duration(minutes: 45)),
          exercises: [
            WorkoutExercise(
              exerciseId: '0025',
              sets: [
                for (var s = 0; s < 3; s++)
                  SetEntry(weightKg: 60 + i.toDouble(), reps: 8),
              ],
            ),
            WorkoutExercise(
              exerciseId: '0030',
              sets: [SetEntry(weightKg: 0, reps: 12)],
            ),
          ],
        ),
      );
    }
    await db.waitForPendingWrites();
    await db.disableNetwork();
    try {
      final windowStart = now.subtract(const Duration(days: 30));
      final samples = <int>[];
      for (var run = 0; run < 10; run++) {
        final timer = Stopwatch()..start();
        final cached = await repository.getCached();
        final window = cached
            .where((s) => !s.startedAt.isBefore(windowStart))
            .toList();
        timer.stop();
        expect(cached, hasLength(60));
        expect(window, hasLength(30));
        samples.add(timer.elapsedMicroseconds);
      }
      final median = _medianUs(samples);
      debugPrint(
        'QA_WP06_04_TIMING path=app-getCached-then-filter mode=$_mode '
        'cached=60 window=30 medianUs=$median samplesUs=$samples',
      );

      // The M1 spike's method: a 30-day range query served by the cache.
      final workouts = db
          .collection('users')
          .doc(auth.currentUser!.uid)
          .collection('workouts');
      final rangeSamples = <int>[];
      for (var run = 0; run < 10; run++) {
        final timer = Stopwatch()..start();
        final snapshot = await workouts
            .where(
              'startedAt',
              isGreaterThanOrEqualTo: Timestamp.fromDate(windowStart),
            )
            .orderBy('startedAt', descending: true)
            .get(const GetOptions(source: Source.cache));
        timer.stop();
        expect(snapshot.docs, hasLength(30));
        rangeSamples.add(timer.elapsedMicroseconds);
      }
      final rangeMedian = _medianUs(rangeSamples);
      debugPrint(
        'QA_WP06_04_TIMING path=cache-range-query mode=$_mode cached=60 '
        'window=30 medianUs=$rangeMedian samplesUs=$rangeSamples',
      );
      // QA-WP06-04 is defined as the cache query. The app path above is
      // logged for the follow-up in the QA test-run log, not asserted.
      expect(rangeMedian, lessThan(50000));
    } finally {
      await db.enableNetwork();
    }
  });
}
