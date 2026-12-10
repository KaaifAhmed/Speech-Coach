import 'package:flutter/material.dart';

import '../../models/active_session_state.dart';

/// Compact, scrollable real-time transcription box at the bottom of ConversationScreen.
class TranscriptionBox extends StatelessWidget {
  const TranscriptionBox({super.key, required this.entries});

  final List<TranscriptEntry> entries;

  @override
  Widget build(BuildContext context) {
    TranscriptEntry? latestLearnerEntry;
    TranscriptEntry? latestAiEntry;
    for (final entry in entries) {
      if (entry.role == 'learner') {
        latestLearnerEntry = entry;
      } else if (entry.role == 'ai') {
        latestAiEntry = entry;
      }
    }

    final currentEntries = [?latestLearnerEntry, ?latestAiEntry];

    return Container(
      height: 120,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.6),
        ),
      ),
      child: currentEntries.isEmpty
          ? Center(
              child: Text(
                'Live transcript will appear here...',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final entry in currentEntries)
                  _TranscriptBubble(entry: entry),
              ],
            ),
    );
  }
}

class _TranscriptBubble extends StatelessWidget {
  const _TranscriptBubble({required this.entry});

  final TranscriptEntry entry;

  @override
  Widget build(BuildContext context) {
    final isLearner = entry.role == 'learner';
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: isLearner ? 'Your transcript' : 'AI transcript',
      child: Align(
        alignment: isLearner ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isLearner
                  ? colorScheme.primaryContainer
                  : colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              entry.text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isLearner
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
