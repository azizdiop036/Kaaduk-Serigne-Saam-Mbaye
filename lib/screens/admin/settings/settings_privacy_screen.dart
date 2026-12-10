import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/admin_provider.dart';
import '../../../providers/content_settings_provider.dart';
import '../../more/privacy_policy_screen.dart' show defaultPrivacyPolicyText;
import 'settings_common.dart';

class SettingsPrivacyScreen extends ConsumerStatefulWidget {
  const SettingsPrivacyScreen({super.key});

  @override
  ConsumerState<SettingsPrivacyScreen> createState() =>
      _SettingsPrivacyScreenState();
}

class _SettingsPrivacyScreenState extends ConsumerState<SettingsPrivacyScreen> {
  final _textController = TextEditingController();
  bool _initialized = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textAsync = ref.watch(privacyPolicyTextProvider);
    final controller = ref.read(adminControllerProvider);

    if (!_initialized && textAsync.hasValue) {
      _textController.text = (textAsync.value?.trim().isNotEmpty ?? false)
          ? textAsync.value!.trim()
          : defaultPrivacyPolicyText.trim();
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Politique de confidentialité')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Une ligne commençant par "## " devient un titre de section. Laissez une '
            'ligne vide entre deux sections. Les autres symboles (**, ###, ---) ne sont '
            'pas interprétés et s\'afficheraient tels quels.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          // Grows with the text so the whole policy is visible.
          TextField(
            controller: _textController,
            minLines: 12,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
                border: OutlineInputBorder(), alignLabelWithHint: true),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => saveSetting(
              context,
              () => controller.updatePrivacyPolicy(_textController.text.trim()),
              success: 'Politique enregistrée.',
            ),
            child: const Text('Enregistrer la politique'),
          ),
        ],
      ),
    );
  }
}
