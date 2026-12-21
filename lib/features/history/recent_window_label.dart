import 'package:flutter/material.dart';

/// Says that a list covers the last 30 days, not the whole history.
class RecentWindowLabel extends StatelessWidget {
  const RecentWindowLabel({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text('Last 30 days', style: Theme.of(context).textTheme.bodySmall),
  );
}
