import 'package:flutter/material.dart';

/// Non-destructive banner shown when WebSocket drops mid-session (FR-08, NFR-05).
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({
    super.key,
    required this.onRetry,
    required this.onEndAndSave,
  });

  final VoidCallback onRetry;
  final VoidCallback onEndAndSave;

  @override
  Widget build(BuildContext context) {
    return MaterialBanner(
      backgroundColor: Theme.of(context).colorScheme.errorContainer,
      content: const Text(
        'Connection lost. Your session is still safe.',
      ),
      actions: [
        TextButton(
          onPressed: onRetry,
          child: const Text('Retry Connection'),
        ),
        TextButton(
          onPressed: onEndAndSave,
          child: const Text('End & Save Session'),
        ),
      ],
    );
  }
}
