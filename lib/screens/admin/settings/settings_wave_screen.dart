import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/admin_provider.dart';
import '../../../providers/content_settings_provider.dart';
import 'settings_common.dart';

class SettingsWaveScreen extends ConsumerStatefulWidget {
  const SettingsWaveScreen({super.key});

  @override
  ConsumerState<SettingsWaveScreen> createState() => _SettingsWaveScreenState();
}

class _SettingsWaveScreenState extends ConsumerState<SettingsWaveScreen> {
  final _waveLinkController = TextEditingController();
  final _donationTitleController = TextEditingController();
  final _donationSubtitleController = TextEditingController();
  bool _initialized = false;

  @override
  void dispose() {
    _waveLinkController.dispose();
    _donationTitleController.dispose();
    _donationSubtitleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waveLinkAsync = ref.watch(waveLinkSettingProvider);
    final donationsAsync = ref.watch(donationsEnabledSettingProvider);
    final donationTitleAsync = ref.watch(donationCardTitleProvider);
    final donationSubtitleAsync = ref.watch(donationCardSubtitleProvider);
    final controller = ref.read(adminControllerProvider);

    if (!_initialized &&
        waveLinkAsync.hasValue &&
        donationTitleAsync.hasValue &&
        donationSubtitleAsync.hasValue) {
      _waveLinkController.text = waveLinkAsync.value ?? '';
      _donationTitleController.text = donationTitleAsync.value ?? '';
      _donationSubtitleController.text = donationSubtitleAsync.value ?? '';
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Dons (Wave)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Lien de don Wave',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _waveLinkController,
            decoration: const InputDecoration(
              hintText: 'https://wave.com/...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => saveSetting(
              context,
              () => controller.updateWaveLink(_waveLinkController.text.trim()),
              success: 'Lien Wave enregistré.',
            ),
            child: const Text('Enregistrer le lien'),
          ),
          const SizedBox(height: 24),
          donationsAsync.when(
            data: (value) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Activer les dons (Wave)'),
              value: value == 'true',
              onChanged: (enabled) => controller.setDonationsEnabled(enabled),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),
          Text('Texte de la carte "Soutenir le projet"',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _donationTitleController,
            decoration: const InputDecoration(
              labelText: 'Titre',
              hintText: 'Soutenir le projet',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _donationSubtitleController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Sous-titre',
              hintText:
                  'Votre soutien nous aide à préserver et diffuser les enseignements.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => saveSetting(
              context,
              () => controller.updateDonationCardText(
                title: _donationTitleController.text.trim(),
                subtitle: _donationSubtitleController.text.trim(),
              ),
              success: 'Texte enregistré.',
            ),
            child: const Text('Enregistrer le texte'),
          ),
        ],
      ),
    );
  }
}
