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
      // The live query behind the history and analyzer screens (up to its first
      // result) and the one-off cache read. The same reads without a bound are
      // logged as the baseline from before #70 and are not checked.
      final paths = <String, Future<List<WorkoutSession>> Function()>{
        'watch-all': () => repository.watch().first,
        'getCached-all': repository.getCached,
        'watch-30d': () => repository.watch(since: windowStart).first,
        'getCached-30d': () => repository.getCached(since: windowStart),
      };
      final medians = <String, double>{};
      for (final MapEntry(key: path, value: read) in paths.entries) {
        final samples = <int>[];
        for (var run = 0; run < 10; run++) {
          final timer = Stopwatch()..start();
          final sessions = await read();
          timer.stop();
          expect(sessions, hasLength(path.endsWith('-30d') ? 30 : 60));
          samples.add(timer.elapsedMicroseconds);
        }
        medians[path] = _medianUs(samples);
        debugPrint(
          'QA_WP06_04_TIMING path=app-$path mode=$_mode cached=60 '
          'medianUs=${medians[path]} samplesUs=$samples',
        );
      }
      for (final MapEntry(key: path, value: median) in medians.entries) {
        if (!path.endsWith('-30d')) continue;
        expect(median, lessThan(50000), reason: path);
      }
    } finally {
      await db.enableNetwork();
    }
  });
}
