import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgym_a/core/router.dart';
import 'package:gymgym_a/data/exercise_catalog.dart';
import 'package:gymgym_a/data/models/exercise.dart';
import 'package:gymgym_a/data/models/routine.dart';
import 'package:gymgym_a/data/models/routine_item.dart';
import 'package:gymgym_a/data/repositories/fake_routine_repository.dart';
import 'package:gymgym_a/features/routines/routine_detail_screen.dart';
import 'package:gymgym_a/features/routines/starter_programs.dart';
import 'package:gymgym_a/features/routines/starter_programs_screen.dart';

import '../../helpers/routine_app.dart';

/// The split tag each starter day's exercises must carry in the catalog.
const _dayTags = {
  'Push': 'push',
  'Pull': 'pull',
  'Legs': 'legs',
  'Upper': 'upper',
  'Lower': 'lower',
  'Full Body': 'full_body',
};

Routine _routine(String id, int order) => Routine(
  id: id,
  name: 'My $id',
  order: order,
  items: [RoutineItem(exerciseId: '1', targetSets: 3)],
  source: 'custom',
  updatedAt: DateTime.utc(2026, 12, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('starter program data', () {
    late Map<String, Exercise> catalog;

    setUpAll(() async {
      catalog = {
        for (final exercise in await const ExerciseCatalog().load())
          exercise.id: exercise,
      };
    });

    test('offers the three programs PPL, Upper/Lower and Full Body', () {
      expect(starterPrograms.map((p) => p.name), [
        'Push/Pull/Legs',
        'Upper/Lower',
        'Full Body',
      ]);
      expect(starterPrograms.map((p) => p.source), [
        'starter:ppl',
        'starter:upper-lower',
        'starter:full-body',
      ]);
      expect(starterPrograms.map((p) => p.days.map((d) => d.name).toList()), [
        ['Push', 'Pull', 'Legs'],
        ['Upper', 'Lower'],
        ['Full Body'],
      ]);
    });

    test('every exercise exists in the catalog and fits its day', () {
      for (final program in starterPrograms) {
        for (final day in program.days) {
          final ids = day.items.map((i) => i.exerciseId).toList();
          expect(ids.toSet(), hasLength(ids.length), reason: day.name);
          expect(ids.length, inInclusiveRange(1, 15), reason: day.name);
          for (final item in day.items) {
            final exercise = catalog[item.exerciseId];
            expect(exercise, isNotNull, reason: item.exerciseId);
            expect(
              exercise!.splitTags,
              contains(_dayTags[day.name]),
              reason: '${exercise.name} on ${day.name}',
            );
            expect(item.targetSets, greaterThan(0));
          }
        }
      }
    });
  });

  test(
    'starterRoutines copies each day with fresh ids and the next orders',
    () {
      var next = 0;
      final updatedAt = DateTime.utc(2026, 12, 7);
      final ppl = starterPrograms.first;
      final routines = starterRoutines(
        ppl,
        firstOrder: 4,
        updatedAt: updatedAt,
        newId: () => 'id-${next++}',
      );

      expect(routines.map((r) => r.id), ['id-0', 'id-1', 'id-2']);
      expect(routines.map((r) => r.name), ['Push', 'Pull', 'Legs']);
      expect(routines.map((r) => r.order), [4, 5, 6]);
      expect(routines.every((r) => r.source == 'starter:ppl'), isTrue);
      expect(routines.every((r) => r.updatedAt == updatedAt), isTrue);
      expect(
        routines.first.items.map((i) => (i.exerciseId, i.targetSets)),
        ppl.days.first.items.map((i) => (i.exerciseId, i.targetSets)),
      );

      // A second copy never reuses the ids of the first.
      final again = starterRoutines(
        ppl,
        firstOrder: 7,
        updatedAt: updatedAt,
        newId: () => 'id-${next++}',
      );
      expect(again.map((r) => r.id), ['id-3', 'id-4', 'id-5']);
    },
  );

  testWidgets('the empty routine list links to the starter programs', (
    tester,
  ) async {
    await pumpRoutineApp(tester);

    expect(find.text('No routines yet'), findsOneWidget);
    await tester.tap(find.text('Browse starter programs'));
    await tester.pumpAndSettle();

    expect(find.byType(StarterProgramsScreen), findsOneWidget);
    expect(find.text('Push/Pull/Legs'), findsOneWidget);
    expect(find.text('Upper/Lower'), findsOneWidget);
    expect(find.text('Full Body'), findsWidgets);
  });

  testWidgets('one tap adds every day of a program after existing routines', (
    tester,
  ) async {
    final repository = FakeRoutineRepository(
      routines: [_routine('a', 0), _routine('b', 3)],
    );
    await pumpRoutineApp(tester, repository: repository);

    await tester.tap(find.byTooltip('Starter programs'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-starter-ppl')));
    await tester.pumpAndSettle();

    expect(find.text('Push/Pull/Legs added as 3 routines.'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('Pull'), findsOneWidget);
    expect(find.text('Legs'), findsOneWidget);

    final routines = await repository.watch().first;
    expect(routines.map((r) => r.name), [
      'My a',
      'My b',
      'Push',
      'Pull',
      'Legs',
    ]);
    expect(routines.skip(2).map((r) => r.order), [4, 5, 6]);
    expect(routines.skip(2).every((r) => r.source == 'starter:ppl'), isTrue);
  });

  testWidgets('a program added twice gives two independent copies', (
    tester,
  ) async {
    final repository = FakeRoutineRepository();
    await pumpRoutineApp(
      tester,
      repository: repository,
      location: AppRoutes.routineStarters,
    );

    await _tapAdd(tester, 'full-body');
    await tester.pumpAndSettle();
    expect(find.text('Full Body added to your routines.'), findsOneWidget);
    // Let the SnackBar close; it would cover the bottom card's button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Starter programs'));
    await tester.pumpAndSettle();
    await _tapAdd(tester, 'full-body');
    await tester.pumpAndSettle();

    final routines = await repository.watch().first;
    expect(routines, hasLength(2));
    expect(routines[0].id, isNot(routines[1].id));
    expect(routines.map((r) => r.order), [0, 1]);

    // Editing one copy leaves the other and the program unchanged.
    final edited = routines[0];
    await repository.save(
      Routine(
        id: edited.id,
        name: 'My full body',
        order: edited.order,
        items: edited.items.take(2).toList(),
        source: edited.source,
        updatedAt: DateTime.utc(2026, 12, 8),
      ),
    );
    final after = await repository.watch().first;
    expect(after[0].name, 'My full body');
    expect(after[0].items, hasLength(2));
    expect(after[1].name, 'Full Body');
    expect(after[1].items, hasLength(6));
    expect(starterPrograms.last.days.single.items, hasLength(6));
  });

  testWidgets('an added routine opens like any other routine', (tester) async {
    await pumpRoutineApp(tester, location: AppRoutes.routineStarters);

    await tester.tap(find.byKey(const ValueKey('add-starter-upper-lower')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upper'));
    await tester.pumpAndSettle();

    expect(find.byType(RoutineDetailScreen), findsOneWidget);
    expect(find.byTooltip('Edit routine'), findsOneWidget);
  });
}

/// Scrolls the program's add button into view, then taps it.
Future<void> _tapAdd(WidgetTester tester, String programId) async {
  final button = find.byKey(ValueKey('add-starter-$programId'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
}
