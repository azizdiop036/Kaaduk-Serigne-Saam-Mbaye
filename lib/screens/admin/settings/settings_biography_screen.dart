import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/admin_provider.dart';
import '../../../providers/biography_provider.dart';
import 'settings_common.dart';

/// Biography settings: header subtitle and figures, presentation text and
/// chronology. Séries and the photo count are not edited here; their saved
/// values are left unchanged.
class SettingsBiographyScreen extends ConsumerStatefulWidget {
  const SettingsBiographyScreen({super.key});

  @override
  ConsumerState<SettingsBiographyScreen> createState() =>
      _SettingsBiographyScreenState();
}

class _SettingsBiographyScreenState
    extends ConsumerState<SettingsBiographyScreen> {
  final _subtitleController = TextEditingController();
  final _teachingsLabelController = TextEditingController();
  final _seriesLabelController = TextEditingController();
  final _textController = TextEditingController();
  final _chronologyController = TextEditingController();
  bool _initialized = false;

  @override
  void dispose() {
    _subtitleController.dispose();
    _teachingsLabelController.dispose();
    _seriesLabelController.dispose();
    _textController.dispose();
    _chronologyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final subtitleAsync = ref.watch(freshSettingProvider('biography_subtitle'));
    final teachingsLabelAsync =
        ref.watch(freshSettingProvider('biography_teachings_label'));
    final seriesLabelAsync =
        ref.watch(freshSettingProvider('biography_series_label'));
    final textAsync = ref.watch(freshSettingProvider('biography_text'));
    final chronologyAsync =
        ref.watch(freshSettingProvider('biography_chronology'));
    final controller = ref.read(adminControllerProvider);

    if (!_initialized &&
        subtitleAsync.hasValue &&
        teachingsLabelAsync.hasValue &&
        seriesLabelAsync.hasValue &&
        textAsync.hasValue &&
        chronologyAsync.hasValue) {
      _subtitleController.text = subtitleAsync.value ?? '';
      _teachingsLabelController.text = teachingsLabelAsync.value ?? '';
      _seriesLabelController.text = seriesLabelAsync.value ?? '';
      _textController.text = textAsync.value ?? '';
      _chronologyController.text = chronologyAsync.value ?? '';
      _initialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Biographie')),
      // Save button kept visible above long texts.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  icon: const Icon(Icons.save_outlined),
                  onPressed: () => saveSetting(
                    context,
                    () => controller.updateBiography(
                      subtitle: _subtitleController.text.trim(),
                      teachingsLabel: _teachingsLabelController.text.trim(),
                      seriesLabel: _seriesLabelController.text.trim(),
                      text: _textController.text.trim(),
                      chronology: _chronologyController.text,
                    ),
                    success: 'Biographie enregistrée.',
                  ),
                  label: const Text('Enregistrer la biographie'),
                ),
              ),
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          // Limits line length on wide screens.
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Tout ce que vous réglez ici s\'affiche dans la page Biographie de l\'app. '
                'Les changements sont publiés en appuyant sur « Enregistrer la biographie ».',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              _AdminSection(
                number: 1,
                title: 'En-tête',
                help: 'Le texte affiché sous le nom, en haut de la page.',
                child: TextField(
                  controller: _subtitleController,
                  decoration: const InputDecoration(
                    labelText: 'Sous-titre',
                    hintText: 'Enseignant et guide spirituel',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              _AdminSection(
                number: 2,
                title: 'Chiffres affichés',
                help:
                    'Les deux nombres de l\'en-tête. Laissez un champ VIDE pour le calcul '
                    'automatique (nombre d\'audios publiés, nombre de séries). Remplissez-le '
                    'seulement pour forcer un autre texte, par exemple « 180+ ».',
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _teachingsLabelController,
                        decoration: const InputDecoration(
                          labelText: 'Enseignements',
                          hintText: 'Ex : 180+',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _seriesLabelController,
                        decoration: const InputDecoration(
                          labelText: 'Séries',
                          hintText: 'Vide = automatique',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _AdminSection(
                number: 3,
                title: 'Texte de présentation',
                help: 'Le texte général, en haut de la Biographie.',
                child: TextField(
                  controller: _textController,
                  minLines: 6,
                  maxLines: 14,
                  decoration: const InputDecoration(
                    labelText: 'Texte de la biographie',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ),
              _AdminSection(
                number: 4,
                title: 'Chronologie',
                help:
                    'Une étape par ligne. Commencez la ligne par l\'année pour qu\'elle '
                    'ressorte en doré dans l\'app, par exemple :\n'
                    '1922 : Naissance à Louga\n1998 : Rappel à Dieu',
                child: TextField(
                  controller: _chronologyController,
                  minLines: 4,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    labelText: 'Chronologie',
                    hintText: '1922 : Naissance à Louga\n1998 : Rappel à Dieu',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Numbered section of the form, with a note on where it appears.
class _AdminSection extends StatelessWidget {
  final int number;
  final String title;
  final String help;
  final Widget child;

  const _AdminSection({
    required this.number,
    required this.title,
    required this.help,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    '$number',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              help,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
