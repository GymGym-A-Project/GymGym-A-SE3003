import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../core/theme/gaps.dart';
import '../../core/theme/gym_colors.dart';
import '../../data/exercise_catalog.dart';
import '../../data/models/exercise.dart';
import '../../data/repositories/routine_providers.dart';
import 'routine_order.dart';
import 'starter_programs.dart';

/// The three static starter programs; one tap copies a program's days into
/// the user's routines.
class StarterProgramsScreen extends ConsumerStatefulWidget {
  const StarterProgramsScreen({super.key});

  @override
  ConsumerState<StarterProgramsScreen> createState() =>
      _StarterProgramsScreenState();
}

class _StarterProgramsScreenState extends ConsumerState<StarterProgramsScreen> {
  /// The program being added; blocks a second tap while it is saved.
  String? _adding;

  Future<void> _add(StarterProgram program) async {
    if (_adding != null) return;
    setState(() => _adding = program.id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repository = ref.read(routineRepositoryProvider);
      if (repository == null) throw StateError('Not signed in');
      final routines = starterRoutines(
        program,
        firstOrder: nextRoutineOrder(await repository.watch().first),
        updatedAt: DateTime.now(),
      );
      for (final routine in routines) {
        await repository.save(routine);
      }
      final count = routines.length;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            count == 1
                ? '${program.name} added to your routines.'
                : '${program.name} added as $count routines.',
          ),
        ),
      );
      if (mounted) context.go(AppRoutes.routines);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not add the program. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _adding = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = <String, String>{
      for (final exercise
          in ref.watch(exerciseCatalogProvider).value ?? const <Exercise>[])
        exercise.id: exercise.name,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Starter programs')),
      body: ListView(
        padding: const EdgeInsets.all(Gap.screen),
        children: [
          for (final program in starterPrograms) ...[
            _ProgramCard(
              program,
              exerciseNames: names,
              adding: _adding == program.id,
              onAdd: _adding == null ? () => _add(program) : null,
            ),
            Gap.vM,
          ],
        ],
      ),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard(
    this.program, {
    required this.exerciseNames,
    required this.adding,
    required this.onAdd,
  });

  final StarterProgram program;
  final Map<String, String> exerciseNames;
  final bool adding;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GymColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(program.name, style: theme.textTheme.titleMedium),
            Gap.vS,
            Text(
              program.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textMuted,
              ),
            ),
            for (final day in program.days) ...[
              Gap.vM,
              Text(day.name, style: theme.textTheme.titleSmall),
              Text(
                [
                  for (final item in day.items)
                    '${exerciseNames[item.exerciseId] ?? 'Exercise'} '
                        '× ${item.targetSets}',
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
            ],
            Gap.vL,
            FilledButton.icon(
              key: ValueKey('add-starter-${program.id}'),
              onPressed: onAdd,
              icon: adding
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add),
              label: Text(adding ? 'Adding…' : 'Add to my routines'),
            ),
          ],
        ),
      ),
    );
  }
}
