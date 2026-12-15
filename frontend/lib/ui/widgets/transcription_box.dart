import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../models/active_session_state.dart';

/// Centered, warm-surface transcription card above the mic button.
class TranscriptionBox extends StatelessWidget {
  const TranscriptionBox({
    super.key,
    required this.entries,
    this.onReplay,
  });

  final List<TranscriptEntry> entries;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    final visibleEntries =
        entries.length > 2 ? entries.sublist(entries.length - 2) : entries;

    return Container(
      key: const ValueKey('transcription-box'),
      constraints: const BoxConstraints(maxHeight: 140),
      margin: const EdgeInsets.symmetric(horizontal: 28),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.sand.withValues(alpha: 0.9),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: visibleEntries.isEmpty
                ? Text(
                    'Live transcript will appear here...',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: visibleEntries.map((entry) {
                        final isUser = entry.role == 'learner';
                        return Align(
                          alignment: isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              entry.text,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: isUser
                                        ? AppColors.primary
                                        : AppColors.textPrimary,
                                    fontWeight: isUser
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                  ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
          ),
          if (onReplay != null) ...[
            const SizedBox(width: 8),
            IconButton(
              onPressed: onReplay,
              tooltip: 'Replay AI audio',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: const Icon(
                Icons.replay,
                size: 18,
                color: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
