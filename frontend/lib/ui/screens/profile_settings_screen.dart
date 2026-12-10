import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../widgets/ai_avatar_widget.dart';
import 'onboarding_screen.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  late String _proficiencyLevel;
  late String _feedbackPreference;
  late String _selectedAvatarId;

  @override
  void initState() {
    super.initState();
    final learner = context.read<AppState>().learner;
    _proficiencyLevel = learner?.proficiencyLevel ?? 'intermediate';
    _feedbackPreference = learner?.feedbackPreference ?? 'balanced';
    _selectedAvatarId = learner?.selectedAvatarId ?? 'avatar_1';
  }

  Future<void> _save() async {
    await context.read<AppState>().updateProfile({
      'proficiencyLevel': _proficiencyLevel,
      'feedbackPreference': _feedbackPreference,
      'selectedAvatarId': _selectedAvatarId,
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profile updated')));
    Navigator.of(context).pop();
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need to set up your profile again to continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (shouldLogout != true || !mounted) return;

    try {
      await context.read<AppState>().logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not log out: $e')));
    }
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
            ListTile(title: const Text('Name'), subtitle: Text(learner.name)),
            ListTile(
              title: const Text('Native Language'),
              subtitle: Text(learner.nativeLanguage),
            ),
            const Divider(),
          ],
          const SizedBox(height: 12),
          Text(
            'AI Coach Avatar',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: AiAvatarWidget.avatars.entries.map((entry) {
              final isSelected = _selectedAvatarId == entry.key;
              return ChoiceChip(
                avatar: Icon(entry.value.icon, size: 18),
                label: Text(entry.value.name),
                selected: isSelected,
                onSelected: (_) =>
                    setState(() => _selectedAvatarId = entry.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _proficiencyLevel,
            decoration: const InputDecoration(labelText: 'Proficiency Level'),
            items: const [
              DropdownMenuItem(value: 'beginner', child: Text('Beginner')),
              DropdownMenuItem(value: 'elementary', child: Text('Elementary')),
              DropdownMenuItem(
                value: 'intermediate',
                child: Text('Intermediate'),
              ),
              DropdownMenuItem(
                value: 'upper_intermediate',
                child: Text('Upper Intermediate'),
              ),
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
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: appState.isLoading ? null : _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}
