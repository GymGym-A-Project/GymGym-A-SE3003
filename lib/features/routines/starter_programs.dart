import '../../data/models/routine.dart';
import '../../data/models/routine_item.dart';
import 'routine_draft.dart';

/// One day of a starter program: a routine name and its exercises with their
/// planned set counts, in training order.
class StarterDay {
  const StarterDay(this.name, this.items);

  final String name;
  final List<({String exerciseId, int targetSets})> items;
}

/// A static, ready-made program. Adding it copies each day into the user's
/// routines; the copies are independent and can be edited like any routine.
class StarterProgram {
  const StarterProgram({
    required this.id,
    required this.name,
    required this.description,
    required this.days,
  });

  final String id;
  final String name;
  final String description;
  final List<StarterDay> days;

  /// Stored in [Routine.source], for example `starter:ppl`.
  String get source => 'starter:$id';
}

// Exercise ids come from assets/data/exercises.json. A test checks that each
// one exists and carries the split tag of its day.
const starterPrograms = [
  StarterProgram(
    id: 'ppl',
    name: 'Push/Pull/Legs',
    description: '3 days: chest, shoulders and triceps; back and biceps; legs.',
    days: [
      StarterDay('Push', [
        (exerciseId: '0025', targetSets: 4), // Barbell Bench Press
        (exerciseId: '0314', targetSets: 3), // Dumbbell Incline Bench Press
        (exerciseId: '0405', targetSets: 3), // Dumbbell Seated Shoulder Press
        (exerciseId: '0334', targetSets: 3), // Dumbbell Lateral Raise
        (exerciseId: '0200', targetSets: 3), // Cable Pushdown (Rope)
      ]),
      StarterDay('Pull', [
        (exerciseId: '0027', targetSets: 4), // Barbell Bent Over Row
        (exerciseId: '0150', targetSets: 3), // Cable Bar Lateral Pulldown
        (exerciseId: '0861', targetSets: 3), // Cable Seated Row
        (exerciseId: '0031', targetSets: 3), // Barbell Curl
        (exerciseId: '0313', targetSets: 3), // Dumbbell Hammer Curl
      ]),
      StarterDay('Legs', [
        (exerciseId: '0043', targetSets: 4), // Barbell Full Squat
        (exerciseId: '0085', targetSets: 3), // Barbell Romanian Deadlift
        (exerciseId: '0739', targetSets: 3), // Sled 45° Leg Press
        (exerciseId: '0599', targetSets: 3), // Lever Seated Leg Curl
        (exerciseId: '0605', targetSets: 3), // Lever Standing Calf Raise
      ]),
    ],
  ),
  StarterProgram(
    id: 'upper-lower',
    name: 'Upper/Lower',
    description: '2 days: upper body and lower body.',
    days: [
      StarterDay('Upper', [
        (exerciseId: '0025', targetSets: 4), // Barbell Bench Press
        (exerciseId: '0027', targetSets: 4), // Barbell Bent Over Row
        (exerciseId: '0091', targetSets: 3), // Barbell Seated Overhead Press
        (exerciseId: '0150', targetSets: 3), // Cable Bar Lateral Pulldown
        (exerciseId: '0294', targetSets: 2), // Dumbbell Biceps Curl
        (exerciseId: '0201', targetSets: 2), // Cable Pushdown
      ]),
      StarterDay('Lower', [
        (exerciseId: '0043', targetSets: 4), // Barbell Full Squat
        (exerciseId: '0085', targetSets: 3), // Barbell Romanian Deadlift
        (exerciseId: '0336', targetSets: 3), // Dumbbell Lunge
        (exerciseId: '0585', targetSets: 3), // Lever Leg Extension
        (exerciseId: '0599', targetSets: 3), // Lever Seated Leg Curl
        (exerciseId: '0605', targetSets: 3), // Lever Standing Calf Raise
      ]),
    ],
  ),
  StarterProgram(
    id: 'full-body',
    name: 'Full Body',
    description: '1 day that trains every major muscle group.',
    days: [
      StarterDay('Full Body', [
        (exerciseId: '0043', targetSets: 3), // Barbell Full Squat
        (exerciseId: '0025', targetSets: 3), // Barbell Bench Press
        (exerciseId: '0027', targetSets: 3), // Barbell Bent Over Row
        (exerciseId: '0405', targetSets: 3), // Dumbbell Seated Shoulder Press
        (exerciseId: '0085', targetSets: 3), // Barbell Romanian Deadlift
        (exerciseId: '0274', targetSets: 3), // Crunch Floor
      ]),
    ],
  ),
];

/// New routines for every day of [program], ordered from [firstOrder] on.
/// Each call creates fresh ids, so adding a program twice gives two copies.
List<Routine> starterRoutines(
  StarterProgram program, {
  required int firstOrder,
  required DateTime updatedAt,
  String Function() newId = newRoutineId,
}) => [
  for (final (index, day) in program.days.indexed)
    Routine(
      id: newId(),
      name: day.name,
      order: firstOrder + index,
      items: [
        for (final item in day.items)
          RoutineItem(exerciseId: item.exerciseId, targetSets: item.targetSets),
      ],
      source: program.source,
      updatedAt: updatedAt,
    ),
];
