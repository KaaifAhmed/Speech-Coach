import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../screens/profile_settings_screen.dart';
import '../screens/recap_screen.dart';

/// Top-left hamburger sidebar showing analytics, previous conversations, and profile link.
class ConversationDrawer extends StatefulWidget {
  const ConversationDrawer({super.key});

  @override
  State<ConversationDrawer> createState() => _ConversationDrawerState();
}

class _ConversationDrawerState extends State<ConversationDrawer> {
  String? _expandedSessionId;
  String? _loadingSessionId;
  String? _recapError;

  Future<void> _toggleSession(AppState appState, String sessionId) async {
    if (_expandedSessionId == sessionId) {
      setState(() => _expandedSessionId = null);
      return;
    }

    setState(() {
      _expandedSessionId = sessionId;
      _recapError = null;
    });
    await _loadRecap(appState, sessionId);
  }

  Future<void> _loadRecap(AppState appState, String sessionId) async {
    setState(() {
      _recapError = null;
      _loadingSessionId = sessionId;
    });
    try {
      await appState.fetchSessionRecap(sessionId);
    } catch (e) {
      if (!mounted) return;
      setState(() => _recapError = 'Could not load recap: $e');
    } finally {
      if (mounted) setState(() => _loadingSessionId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final learner = appState.learner;
    final dashboard = appState.dashboard;
    final completedSessions = appState.sessions
        .where((session) => session.status == 'completed')
        .toList();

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
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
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
            else if (completedSessions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No previous conversations yet.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
              ...completedSessions.map((session) {
                final startedAt = session.startedAt.toLocal();
                final localizations = MaterialLocalizations.of(context);
                final isExpanded = _expandedSessionId == session.id;
                final recap = appState.latestRecap?.sessionId == session.id
                    ? appState.latestRecap
                    : null;
                return Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(
                          'Conversation · '
                          '${localizations.formatMediumDate(startedAt)}',
                        ),
                        subtitle: Text(
                          isExpanded ? 'Hide recap' : 'Tap to view recap',
                        ),
                        trailing: Icon(
                          isExpanded ? Icons.expand_less : Icons.expand_more,
                        ),
                        onTap: () => _toggleSession(appState, session.id),
                      ),
                      if (isExpanded)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: _loadingSessionId == session.id
                              ? const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(12),
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              : _recapError != null
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_recapError!),
                                    TextButton(
                                      onPressed: () =>
                                          _loadRecap(appState, session.id),
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                )
                              : recap == null
                              ? const SizedBox.shrink()
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      recap.summary,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    for (final strength in recap.strengths)
                                      ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                          Icons.check_circle_outline,
                                          size: 20,
                                        ),
                                        title: Text(strength),
                                      ),
                                    for (final focus in recap.focusAreas)
                                      ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                          Icons.trending_up,
                                          size: 20,
                                        ),
                                        title: Text(focus),
                                      ),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => const RecapScreen(
                                                isHistorical: true,
                                              ),
                                            ),
                                          );
                                        },
                                        child: const Text('Open full recap'),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
