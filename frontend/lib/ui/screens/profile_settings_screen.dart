import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../state/app_state.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  late String _proficiencyLevel;
  late String _feedbackPreference;

  @override
  void initState() {
    super.initState();
    final learner = context.read<AppState>().learner;
    _proficiencyLevel = learner?.proficiencyLevel ?? 'intermediate';
    _feedbackPreference = learner?.feedbackPreference ?? 'balanced';
  }

  Future<void> _save() async {
    await context.read<AppState>().updateProfile({
      'proficiencyLevel': _proficiencyLevel,
      'feedbackPreference': _feedbackPreference,
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final learner = appState.learner;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Preferences')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (learner != null) ...[
            ListTile(
              title: const Text('Name'),
              subtitle: Text(learner.name),
            ),
            ListTile(
              title: const Text('Native Language'),
              subtitle: Text(learner.nativeLanguage),
            ),
            const Divider(),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _proficiencyLevel,
            decoration: const InputDecoration(labelText: 'Proficiency Level'),
            items: const [
              DropdownMenuItem(value: 'beginner', child: Text('Beginner')),
              DropdownMenuItem(
                  value: 'elementary', child: Text('Elementary')),
              DropdownMenuItem(
                  value: 'intermediate', child: Text('Intermediate')),
              DropdownMenuItem(
                  value: 'upper_intermediate',
                  child: Text('Upper Intermediate')),
            ],
            onChanged: (v) =>
                setState(() => _proficiencyLevel = v ?? 'intermediate'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _feedbackPreference,
            decoration: const InputDecoration(labelText: 'Feedback Preference'),
            items: const [
              DropdownMenuItem(value: 'minimal', child: Text('Minimal')),
              DropdownMenuItem(value: 'balanced', child: Text('Balanced')),
              DropdownMenuItem(value: 'detailed', child: Text('Detailed')),
            ],
            onChanged: (v) =>
                setState(() => _feedbackPreference = v ?? 'balanced'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: appState.isLoading ? null : _save,
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }
}
