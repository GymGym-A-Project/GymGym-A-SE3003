import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/sign_out_button.dart';
import '../../data/auth/auth_providers.dart';
import '../../data/exercise_catalog.dart';
import 'plateau_advice.dart';
import 'plateau_advice_card.dart';
import 'plateau_advice_providers.dart';
import 'plateau_review.dart';

class AnalyzerScreen extends ConsumerWidget {
  const AnalyzerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.id;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analyzer'),
        actions: const [SignOutButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(plateauDisclaimer),
          const SizedBox(height: 16),
          if (uid == null)
            const Text('Please sign in to review your training.')
          else ...[
            Text('Last 30 days', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ref
                .watch(plateauReviewProvider)
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Column(
                    children: [
                      const Text('Could not load your training history.'),
                      TextButton(
                        onPressed: () => ref.invalidate(plateauReviewProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                  data: (review) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${review.sessionCount} completed workouts'),
                      const SizedBox(height: 12),
                      if (!review.engineAvailable)
                        const Text(
                          'Automatic plateau analysis is not available yet.',
                        )
                      else if (review.sessionCount == 0)
                        const Text(
                          'Complete a workout to start building your training history.',
                        )
                      else if (review.findings.isEmpty)
                        const Text(
                          'No plateau detected in the available training history.',
                        )
                      else
                        for (final finding in review.findings)
                          _FindingCard(
                            key: ValueKey(
                              '$uid:${finding.exercise.id}:${jsonEncode(finding.metrics.map((m) => m.toJson()).toList())}:${finding.allowedExerciseIds.join(",")}',
                            ),
                            finding: finding,
                          ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => ref.invalidate(plateauReviewProvider),
                        child: const Text('Refresh analysis'),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _FindingCard extends ConsumerStatefulWidget {
  const _FindingCard({super.key, required this.finding});
  final PlateauFinding finding;
  @override
  ConsumerState<_FindingCard> createState() => _FindingCardState();
}

class _FindingCardState extends ConsumerState<_FindingCard> {
  PlateauAdvice? _advice;
  bool _busy = false;

  Future<void> _explain() async {
    if (_busy) return;
    setState(() => _busy = true);
    final catalog = ref.read(exerciseCatalogProvider).value;
    if (catalog == null) {
      setState(() => _busy = false);
      return;
    }
    final finding = widget.finding;
    final advice = await ref
        .read(plateauAdviceClientProvider)
        .explain(
          exercises: {finding.exercise.id: finding.metrics},
          allowedExerciseIds: finding.allowedExerciseIds,
          catalog: catalog,
        );
    if (mounted) {
      setState(() {
        _advice = advice;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.finding.exercise.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text('Plateau detected by your training rules.'),
              Text(
                '${widget.finding.metrics.length} recorded sessions in this window',
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: ValueKey('explain-${widget.finding.exercise.id}'),
                onPressed: _busy ? null : _explain,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.insights),
                label: Text(
                  _busy
                      ? 'Getting explanation…'
                      : _advice == null
                      ? 'Explain plateau'
                      : 'Retry explanation',
                ),
              ),
            ],
          ),
        ),
      ),
      if (_advice != null) PlateauAdviceCard(advice: _advice!),
    ],
  );
}
