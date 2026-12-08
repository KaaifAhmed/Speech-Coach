import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/active_session_state.dart';
import '../../state/app_state.dart';
import '../widgets/coaching_moment_card.dart';
import '../widgets/connection_banner.dart';
import 'recap_screen.dart';

class ConversationScreen extends StatelessWidget {
  const ConversationScreen({super.key});

  Future<void> _endSession(BuildContext context) async {
    final appState = context.read<AppState>();
    try {
      await appState.endSession();
      if (!context.mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const RecapScreen()));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error ending session: $e')));
    }
  }

  Future<void> _toggleUserTurn(
    BuildContext context,
    AppState appState,
    ActiveSessionState session,
  ) async {
    try {
      if (session.isUserSpeaking) {
        await appState.endUserTurn();
      } else {
        await appState.startUserTurn();
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not access microphone: $e')),
      );
    }
  }

  Future<void> _attachAudio(BuildContext context, AppState appState) async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['wav'],
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!_isWav(bytes)) {
        throw const FormatException('Please choose a valid WAV audio file.');
      }
      await appState.sendAttachedAudio(bytes);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not attach audio: $e')));
    }
  }

  bool _isWav(Uint8List bytes) =>
      bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x41 &&
      bytes[10] == 0x56 &&
      bytes[11] == 0x45;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final session = appState.activeSession;

    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(session.topicOrScenario),
        actions: [
          TextButton(
            onPressed: appState.isLoading ? null : () => _endSession(context),
            child: const Text('End Session'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (session.connectionStatus == ConnectionStatus.error)
            ConnectionBanner(
              onRetry: appState.retryConnection,
              onEndAndSave: () => _endSession(context),
            ),
          if (session.lastAiReply != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        session.isAiSpeaking
                            ? Icons.volume_up
                            : Icons.chat_bubble_outline,
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(session.lastAiReply!)),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: session.coachingMoments.isEmpty
                ? const Center(
                    child: Text(
                      'Speak naturally. Coaching tips will appear here after your turn.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: session.coachingMoments.length,
                    itemBuilder: (context, index) {
                      final moment = session.coachingMoments[
                        session.coachingMoments.length - 1 - index
                      ];
                      return CoachingMomentCard(
                        moment: moment,
                        onFlag: () => appState.flagFeedback(
                          targetType: 'coaching_moment',
                          targetId: moment.id,
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap:
                        appState.isStartingUserTurn ||
                            appState.isSendingAttachedAudio
                        ? null
                        : () => _toggleUserTurn(context, appState, session),
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: session.isUserSpeaking
                          ? Theme.of(context).colorScheme.error
                          : Theme.of(context).colorScheme.primary,
                      child: Icon(
                        appState.isStartingUserTurn
                            ? Icons.hourglass_top
                            : session.isUserSpeaking
                            ? Icons.stop
                            : Icons.mic,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  OutlinedButton.icon(
                    onPressed:
                        appState.isStartingUserTurn ||
                            appState.isSendingAttachedAudio ||
                            session.isUserSpeaking
                        ? null
                        : () => _attachAudio(context, appState),
                    icon: appState.isSendingAttachedAudio
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.attach_file),
                    label: Text(
                      appState.isSendingAttachedAudio
                          ? 'Sending...'
                          : 'Attach audio',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
