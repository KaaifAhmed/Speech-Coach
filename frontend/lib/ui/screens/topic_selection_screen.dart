import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../state/app_state.dart';
import 'conversation_screen.dart';

class TopicSelectionScreen extends StatefulWidget {
  const TopicSelectionScreen({super.key});

  @override
  State<TopicSelectionScreen> createState() => _TopicSelectionScreenState();
}

class _TopicSelectionScreenState extends State<TopicSelectionScreen> {
  final _customCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().fetchTopics();
    });
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _start(String topic) async {
    if (topic.trim().isEmpty) return;
    final appState = context.read<AppState>();
    try {
      await appState.startSession(topic.trim());
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ConversationScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start session: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final topics = appState.topics;

    return Scaffold(
      appBar: AppBar(title: const Text('Choose a Topic')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _customCtrl,
            decoration: InputDecoration(
              labelText: 'Custom topic or scenario',
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                onPressed: () => _start(_customCtrl.text),
              ),
            ),
            onSubmitted: _start,
          ),
          const SizedBox(height: 20),
          Text('Suggested Topics',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...topics.map(
            (t) => Card(
              child: ListTile(
                title: Text(t.title),
                subtitle:
                    t.description.isNotEmpty ? Text(t.description) : null,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _start(t.title),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
