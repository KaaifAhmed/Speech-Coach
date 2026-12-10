import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../state/app_state.dart';
import '../screens/profile_settings_screen.dart';

/// Top-left hamburger sidebar showing analytics, previous conversations, and profile link.
class ConversationDrawer extends StatelessWidget {
  const ConversationDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final learner = appState.learner;
    final dashboard = appState.dashboard;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(learner?.name ?? 'Learner'),
              subtitle: Text(learner?.proficiencyLevel ?? 'intermediate'),
              trailing: IconButton(
                icon: const Icon(Icons.settings_outlined),
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ProfileSettingsScreen(),
                    ),
                  );
                },
              ),
            ),
            const Divider(),
            Text('Analytics', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Sessions: ${dashboard?.totalSessions ?? 0}'),
                        Text(
                          'Minutes: ${dashboard?.totalSpeakingMinutes ?? 0}',
                        ),
                      ],
                    ),
                    if (dashboard != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Focus: ${dashboard.suggestedFocus}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Previous Conversations',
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
            else if (appState.sessions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No previous conversations yet.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              ...appState.sessions.map((session) {
                final startedAt = session.startedAt.toLocal();
                final localizations = MaterialLocalizations.of(context);
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.history, size: 18),
                  title: Text(localizations.formatMediumDate(startedAt)),
                  subtitle: Text(
                    '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(startedAt))} · '
                    '${session.status}',
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
