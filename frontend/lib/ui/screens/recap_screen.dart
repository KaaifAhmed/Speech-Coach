import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../widgets/coaching_moment_card.dart';

class RecapScreen extends StatelessWidget {
  const RecapScreen({super.key, this.isHistorical = false});

  final bool isHistorical;

  Future<void> _returnToDashboard(BuildContext context) async {
    final appState = context.read<AppState>();
    try {
      await appState.startSession();
      if (!context.mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start a new conversation: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final recap = appState.latestRecap;

    if (recap == null) {
      return const Scaffold(body: Center(child: Text('No recap available.')));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Session Recap')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Summary',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: recap.isFlagged
                            ? null
                            : () => appState.flagFeedback(
                                targetType: 'recap',
                                targetId: recap.sessionId,
                              ),
                        child: Text(
                          recap.isFlagged
                              ? 'Flagged'
                              : 'Not helpful / Inaccurate',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(recap.summary),
                ],
              ),
            ),
          ),
          if (recap.strengths.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Strengths', style: Theme.of(context).textTheme.titleMedium),
            ...recap.strengths.map(
              (s) => ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: Text(s),
              ),
            ),
          ],
          if (recap.focusAreas.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Focus Areas', style: Theme.of(context).textTheme.titleMedium),
            ...recap.focusAreas.map(
              (f) => ListTile(
                leading: const Icon(Icons.trending_up),
                title: Text(f),
              ),
            ),
          ],
          if (recap.coachingMoments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Coaching Moments',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ...recap.coachingMoments.map(
              (m) => CoachingMomentCard(
                moment: m,
                onFlag: () => appState.flagFeedback(
                  targetType: 'coaching_moment',
                  targetId: m.id,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: appState.isLoading
                ? null
                : isHistorical
                ? () => Navigator.of(context).pop()
                : () => _returnToDashboard(context),
            child: Text(
              isHistorical ? 'Back to Conversation' : 'Back to Dashboard',
            ),
          ),
        ],
      ),
    );
  }
}
