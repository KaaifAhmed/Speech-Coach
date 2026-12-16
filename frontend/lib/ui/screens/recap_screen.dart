import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../state/app_state.dart';
import '../widgets/coaching_moment_card.dart';

class RecapScreen extends StatelessWidget {
  const RecapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final recap = appState.latestRecap;

    if (recap == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final improvements = recap.focusAreas
        .where((a) => !a.startsWith('Next focus:'))
        .toList();
    final nextFocusList = recap.focusAreas
        .where((a) => a.startsWith('Next focus:'))
        .map((a) => a.replaceFirst('Next focus:', '').trim())
        .toList();

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            onPressed: recap.isFlagged
                ? null
                : () => appState.flagFeedback(
                      targetType: 'recap',
                      targetId: recap.sessionId,
                    ),
            tooltip: recap.isFlagged
                ? 'Reported'
                : 'Report inaccurate or unhelpful',
            icon: Icon(
              recap.isFlagged ? Icons.flag : Icons.outlined_flag,
              color: recap.isFlagged
                  ? AppColors.textDisabled
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            const Icon(
              Icons.bar_chart_rounded,
              size: 42,
              color: AppColors.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Great conversation!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              "Here's your recap.",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 24),
            _RecapHighlightCard(
              icon: Icons.check,
              iconColor: AppColors.success,
              title: 'What you did well',
              body: recap.strengths.isNotEmpty
                  ? recap.strengths.join('\n')
                  : recap.summary,
            ),
            if (improvements.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RecapHighlightCard(
                icon: Icons.star_rounded,
                iconColor: AppColors.warning,
                title: 'Something to improve',
                body: improvements.join('\n'),
              ),
            ],
            if (nextFocusList.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RecapHighlightCard(
                icon: Icons.track_changes,
                iconColor: AppColors.info,
                title: 'Your next focus',
                body: nextFocusList.join('\n'),
              ),
            ],
            if (recap.coachingMoments.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Coaching Moments',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ...recap.coachingMoments.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CoachingCard(
                    moment: m,
                    onFlag: () => appState.flagFeedback(
                      targetType: 'coaching_moment',
                      targetId: m.id,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Back to Conversation'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecapHighlightCard extends StatelessWidget {
  const _RecapHighlightCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: iconColor,
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
