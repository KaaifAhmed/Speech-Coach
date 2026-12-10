import 'package:flutter/material.dart';
import '../../models/active_session_state.dart';

/// Compact, scrollable real-time transcription box at the bottom of ConversationScreen.
class TranscriptionBox extends StatelessWidget {
  const TranscriptionBox({
    super.key,
    required this.entries,
  });

  final List<TranscriptEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: entries.isEmpty
          ? Center(
              child: Text(
                'Live transcript will appear here...',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            )
          : ListView.builder(
              reverse: true,
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[entries.length - 1 - index];
                final isUser = entry.role == 'learner';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.bodySmall,
                      children: [
                        TextSpan(
                          text: isUser ? 'You: ' : 'AI: ',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isUser
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.secondary,
                          ),
                        ),
                        TextSpan(text: entry.text),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
