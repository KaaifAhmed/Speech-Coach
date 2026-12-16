import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../state/app_state.dart';
import '../screens/profile_settings_screen.dart';
import '../screens/recap_screen.dart';

/// Top-left hamburger sidebar showing analytics, recent conversations, and profile link.
class ConversationDrawer extends StatelessWidget {
  const ConversationDrawer({super.key});

  String _formatDateLabel(BuildContext context, DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);
    final diff = today.difference(date).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return MaterialLocalizations.of(context).formatMediumDate(local);
  }

  String _formatLevel(String? level) {
    if (level == null || level.isEmpty) return 'Intermediate';
    return level
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final learner = appState.learner;
    final dashboard = appState.dashboard;
    final completedSessions = appState.sessions
        .where((s) => s.status == 'completed')
        .toList();

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.secondary.withValues(alpha: 0.45),
                  child: const Icon(
                    Icons.person_outline,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        learner?.name ?? 'Learner',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      Text(
                        _formatLevel(learner?.proficiencyLevel),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.settings_outlined,
                    color: AppColors.textPrimary,
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ProfileSettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: AppColors.sand),
            // const SizedBox(height: 12),
            // Text('Analytics', style: Theme.of(context).textTheme.titleSmall),
            // const SizedBox(height: 8),
            // Card(
            //   child: Padding(
            //     padding: const EdgeInsets.all(12),
            //     child: Column(
            //       crossAxisAlignment: CrossAxisAlignment.start,
            //       children: [
            //         Wrap(
            //           spacing: 16,
            //           runSpacing: 8,
            //           children: [
            //             Text('Sessions: ${dashboard?.totalSessions ?? 0}'),
            //             Text(
            //               'Minutes: ${dashboard?.totalSpeakingMinutes ?? 0}',
            //             ),
            //           ],
            //         ),
            //         if (dashboard != null) ...[
            //           const SizedBox(height: 8),
            //           Text(
            //             'Focus: ${dashboard.suggestedFocus}',
            //             style: Theme.of(context).textTheme.bodySmall,
            //           ),
            //         ],
            //       ],
            //     ),
            //   ),
            // ),
            const SizedBox(height: 20),
            Text(
              'Recent conversations',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            if (appState.sessionsErrorMessage != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appState.sessionsErrorMessage!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  TextButton(
                    onPressed: appState.fetchSessions,
                    child: const Text('Retry'),
                  ),
                ],
              )
            else if (completedSessions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No recent conversations yet.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              ...completedSessions.map((session) {
                final title = (session.title?.trim().isNotEmpty ?? false)
                    ? session.title!.trim()
                    : 'Conversation';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                  ),
                  subtitle: Text(
                    _formatDateLabel(context, session.startedAt),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.textTertiary,
                  ),
                  onTap: () {
                    final navigator = Navigator.of(context);
                    navigator.pop();
                    appState.fetchSessionRecap(session.id);
                    navigator.push(
                      MaterialPageRoute(builder: (_) => const RecapScreen()),
                    );
                  },
                );
              }),
          ],
        ),
      ),
    );
  }
}
