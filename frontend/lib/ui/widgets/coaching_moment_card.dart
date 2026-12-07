import 'package:flutter/material.dart';
import '../../models/coaching_moment.dart';

/// Non-intrusive card displaying a single CoachingMoment with flag action (FR-16).
class CoachingMomentCard extends StatelessWidget {
  const CoachingMomentCard({
    super.key,
    required this.moment,
    required this.onFlag,
  });

  final CoachingMoment moment;
  final VoidCallback onFlag;

  @override
  Widget build(BuildContext context) {
    final isCorrection = moment.category == 'correction';
    final badgeColor = isCorrection
        ? Theme.of(context).colorScheme.primaryContainer
        : Theme.of(context).colorScheme.secondaryContainer;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isCorrection ? 'Correction' : 'Naturalness',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: moment.isFlagged ? null : onFlag,
                  child: Text(
                    moment.isFlagged ? 'Flagged' : 'Not helpful / Inaccurate',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            if (moment.originalText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'You said: "${moment.originalText}"',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(decoration: TextDecoration.lineThrough),
              ),
            ],
            if (moment.suggestedText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Try: "${moment.suggestedText}"',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
            if (moment.explanation.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(moment.explanation,
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
