import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/active_session_state.dart';
import '../../state/app_state.dart';
import '../widgets/ai_avatar_widget.dart';
import '../widgets/coaching_history.dart';
import '../widgets/coaching_overlay.dart';
import '../widgets/connection_banner.dart';
import '../widgets/conversation_drawer.dart';
import '../widgets/transcription_box.dart';
import 'recap_screen.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key});

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appState = context.read<AppState>();
      if (appState.activeSession == null && !appState.isLoading) {
        appState.startSession().catchError((_) {});
      }
    });
  }

  Future<void> _endSession(BuildContext context) async {
    final appState = context.read<AppState>();
    try {
      await appState.endSession();
      if (!context.mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const RecapScreen()));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error ending session: $e')));
    }
  }

  Future<void> _toggleMicrophone(
    BuildContext context,
    AppState appState,
    bool isUserSpeaking,
  ) async {
    try {
      if (isUserSpeaking) {
        await appState.endUserTurn();
      } else {
        await appState.startUserTurn();
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not access the microphone. Check your browser permission '
            'and use HTTPS or localhost. Details: $e',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final session = appState.activeSession;
    final microphoneDisabled =
        appState.isStartingUserTurn ||
        appState.isSendingAttachedAudio ||
        session?.isAiSpeaking == true;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/logo-light.png', height: 28),
        actions: [
          if (session != null)
            TextButton(
              onPressed: appState.isLoading ? null : () => _endSession(context),
              child: const Text('End Session'),
            )
          else
            TextButton(
              onPressed: appState.isLoading
                  ? null
                  : () => appState.startSession(),
              child: const Text('New Session'),
            ),
        ],
      ),
      drawer: const ConversationDrawer(),
      body: SafeArea(
        top: false,
        child: session == null
            ? Center(
                child: appState.isLoading
                    ? const CircularProgressIndicator()
                    : FilledButton.icon(
                        onPressed: () => appState.startSession(),
                        icon: const Icon(Icons.mic),
                        label: const Text('Start Conversation'),
                      ),
              )
            : Column(
                children: [
                  if (appState.errorMessage != null)
                    MaterialBanner(
                      content: Text(appState.errorMessage!),
                      actions: [
                        TextButton(
                          onPressed: () => appState.clearErrorMessage(),
                          child: const Text('Dismiss'),
                        ),
                      ],
                    ),
                  if (session.connectionStatus == ConnectionStatus.error)
                    ConnectionBanner(
                      onRetry: appState.retryConnection,
                      onEndAndSave: () => _endSession(context),
                    ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AiAvatarWidget(
                          avatarId: appState.selectedAvatarId,
                          avatarState: session.avatarState,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TranscriptionBox(
                    entries: session.liveTranscript,
                    onReplay: appState.canReplayLastAiAudio
                        ? appState.replayLastAiAudio
                        : null,
                  ),
                  CoachingOverlay(
                    moment: appState.activeUnacknowledgedCoaching,
                    onAcknowledge: appState.acknowledgeCoachingMoment,
                    onFlag: (id) => appState.flagFeedback(
                      targetType: 'coaching_moment',
                      targetId: id,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CoachingHistoryButton(
                          hasUnread: appState.hasUnreadCoaching,
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => CoachingHistorySheet(
                                moments: session.coachingMoments,
                                onFlag: (id) => appState.flagFeedback(
                                  targetType: 'coaching_moment',
                                  targetId: id,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 24),
                        GestureDetector(
                      onTap: microphoneDisabled
                          ? null
                          : () => _toggleMicrophone(
                              context,
                              appState,
                              session.isUserSpeaking,
                            ),
                      child: CircleAvatar(
                        radius: 40,
                        backgroundColor: session.isUserSpeaking
                            ? Theme.of(context).colorScheme.error
                            : microphoneDisabled
                            ? Theme.of(context).colorScheme.onSurface
                                  .withValues(alpha: 0.38)
                            : Theme.of(context).colorScheme.primary,
                        child: Icon(
                          microphoneDisabled && !session.isUserSpeaking
                              ? Icons.hourglass_top
                              : session.isUserSpeaking
                              ? Icons.stop
                              : Icons.mic,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    const SizedBox(width: 58),
                  ],
                ),
              ),
                ],
              ),
      ),
    );
  }
}
