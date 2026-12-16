import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/network/api_client.dart';
import 'core/navigation/app_route_observer.dart';
import 'core/theme/app_theme.dart';
import 'services/auth_storage.dart';
import 'state/app_state.dart';
import 'ui/screens/conversation_screen.dart';
import 'ui/screens/onboarding_screen.dart';

void main() {
  final authStorage = AuthStorage();
  final apiClient = ApiClient(authStorage: authStorage);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(apiClient: apiClient, authStorage: authStorage),
      child: const SpeechCoachApp(),
    ),
  );
}

class SpeechCoachApp extends StatelessWidget {
  const SpeechCoachApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TalkingBud',
      theme: AppTheme.lightTheme,
      navigatorObservers: [appRouteObserver],
      home: const _LaunchGate(),
    );
  }
}

class _LaunchGate extends StatefulWidget {
  const _LaunchGate();

  @override
  State<_LaunchGate> createState() => _LaunchGateState();
}

class _LaunchGateState extends State<_LaunchGate> {
  late final Future<bool> _restoreFuture;

  @override
  void initState() {
    super.initState();
    _restoreFuture = context.read<AppState>().tryRestoreSession();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _restoreFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return (snapshot.data ?? false)
            ? const ConversationScreen()
            : const OnboardingScreen();
      },
    );
  }
}
