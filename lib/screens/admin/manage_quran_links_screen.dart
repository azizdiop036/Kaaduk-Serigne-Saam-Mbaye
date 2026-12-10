import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../models/quran_link.dart';
import '../../providers/admin_provider.dart';
import '../../providers/library_provider.dart';
import 'admin_confirm.dart';

class ManageQuranLinksScreen extends ConsumerWidget {
  const ManageQuranLinksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linksAsync = ref.watch(quranLinksProvider);
    final audiosAsync = ref.watch(publishedAudiosProvider);
    final controller = ref.read(adminControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liens Coran ↔ enseignements'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddDialog(context, ref),
          ),
        ],
      ),
      body: linksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (links) {
          final audios = audiosAsync.valueOrNull ?? [];
          final audiosById = {for (final a in audios) a.id: a};
          if (links.isEmpty) {
            return const Center(child: Text('Aucun lien pour le moment.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: links.length,
            itemBuilder: (context, index) {
              final link = links[index];
              final audio = audiosById[link.audioId];
              return Card(
                child: ListTile(
                  title: Text('Sourate ${link.surah}, verset ${link.ayah}'),
                  subtitle: Text(
                    audio?.title ?? link.audioId,
                    style: TextStyle(color: AppTheme.accentOf(context)),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final confirmed = await confirmDangerousAction(
                        context,
                        title: 'Supprimer ce lien ?',
                        message:
                            'Le lien entre la sourate ${link.surah}, verset ${link.ayah} '
                            'et « ${audio?.title ?? link.audioId} » sera supprimé.',
                      );
                      if (confirmed) await controller.deleteQuranLink(link.id);
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    final surahController = TextEditingController();
    final ayahController = TextEditingController();
    final noteController = TextEditingController();
    final audios = ref.read(publishedAudiosProvider).valueOrNull ?? [];
    String? audioId = audios.isNotEmpty ? audios.first.id : null;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nouveau lien'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: surahController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Numéro de sourate (1-114)'),
              ),
              TextField(
                controller: ayahController,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Numéro de verset'),
              ),
              TextField(
                controller: noteController,
                decoration:
                    const InputDecoration(labelText: 'Note (optionnel)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: audioId,
                decoration:
                    const InputDecoration(labelText: 'Enseignement lié'),
                items: audios
                    .map((a) =>
                        DropdownMenuItem(value: a.id, child: Text(a.title)))
                    .toList(),
                onChanged: (value) => audioId = value,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final surah = int.tryParse(surahController.text.trim());
              final ayah = int.tryParse(ayahController.text.trim());
              if (surah == null || ayah == null || audioId == null) return;
              await ref.read(adminControllerProvider).createQuranLink(
                    QuranLink(
                      id: '',
                      surah: surah,
                      ayah: ayah,
                      note: noteController.text.trim().isEmpty
                          ? null
                          : noteController.text.trim(),
                      audioId: audioId!,
                      createdAt: DateTime.now(),
                    ),
                  );
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }
}
