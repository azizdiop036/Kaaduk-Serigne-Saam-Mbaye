import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/admin_provider.dart';
import '../../../providers/content_settings_provider.dart';
import 'settings_common.dart';

class SettingsShareScreen extends ConsumerStatefulWidget {
  const SettingsShareScreen({super.key});

  @override
  ConsumerState<SettingsShareScreen> createState() =>
      _SettingsShareScreenState();
}

class _SettingsShareScreenState extends ConsumerState<SettingsShareScreen> {
  final _linkController = TextEditingController();
  final _messageController = TextEditingController();
  bool _initialized = false;

  @override
  void dispose() {
    _linkController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final linkAsync = ref.watch(shareLinkProvider);
    final messageAsync = ref.watch(shareMessageProvider);
    final controller = ref.read(adminControllerProvider);

    if (!_initialized && linkAsync.hasValue && messageAsync.hasValue) {
      _linkController.text = linkAsync.value ?? 'https://kaddugserignesaam.com';
      _messageController.text = messageAsync.value ??
          'Découvre "Kaddug Seriñ Saam Mbay", l’application dédiée aux '
              'enseignements de Seriñ Saam Mbay : ${linkAsync.value ?? 'https://kaddugserignesaam.com'}';
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Partager l\'application')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _linkController,
            decoration: const InputDecoration(
              labelText: 'Lien de l\'application',
              hintText: 'https://...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _messageController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Message de partage',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => saveSetting(
              context,
              () => controller.updateShareSettings(
                link: _linkController.text.trim(),
                message: _messageController.text.trim(),
              ),
              success: 'Partage enregistré.',
            ),
            child: const Text('Enregistrer le partage'),
          ),
        ],
      ),
    );
  }
}
