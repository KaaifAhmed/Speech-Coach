import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../models/coaching_moment.dart';
import 'coaching_moment_card.dart';

/// Lightbulb button with unread indicator that opens CoachingHistorySheet.
class CoachingHistoryButton extends StatelessWidget {
  const CoachingHistoryButton({
    super.key,
    required this.hasUnread,
    required this.onPressed,
  });

  final bool hasUnread;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: onPressed,
          tooltip: 'Coaching history',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.sand),
            padding: const EdgeInsets.all(18),
          ),
          icon: const Icon(
            Icons.lightbulb_outline,
            color: AppColors.primary,
            size: 28,
          ),
        ),
        if (hasUnread)
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              key: const ValueKey('coaching-unread-dot'),
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: AppColors.terracotta,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}

/// Modal bottom sheet displaying all coaching items from the current session.
class CoachingHistorySheet extends StatelessWidget {
  const CoachingHistorySheet({
    super.key,
    required this.moments,
    required this.onFlag,
  });

  final List<CoachingMoment> moments;
  final ValueChanged<String> onFlag;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    Text(
                      'Coaching History',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const Spacer(),
                    Text(
                      '${moments.length}',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: moments.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No coaching tips yet in this conversation. Keep speaking naturally!',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: moments.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final moment = moments[index];
                          return CoachingHistoryItem(
                            moment: moment,
                            onFlag: () => onFlag(moment.id),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Individual coaching item in CoachingHistorySheet, distinguishing
/// acknowledged vs unacknowledged items.
class CoachingHistoryItem extends StatelessWidget {
  const CoachingHistoryItem({
    super.key,
    required this.moment,
    required this.onFlag,
  });

  final CoachingMoment moment;
  final VoidCallback onFlag;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: moment.isAcknowledged ? 0.85 : 1.0,
      child: CoachingCard(
        moment: moment,
        onFlag: onFlag,
      ),
    );
  }
}
