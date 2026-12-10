import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/url_validation.dart';
import '../../models/audio_teaching.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/library_provider.dart';
import 'admin_confirm.dart';

class ManageAudioScreen extends ConsumerStatefulWidget {
  final String? initialEditAudioId;
  const ManageAudioScreen({super.key, this.initialEditAudioId});

  @override
  ConsumerState<ManageAudioScreen> createState() => _ManageAudioScreenState();
}

class _ManageAudioScreenState extends ConsumerState<ManageAudioScreen> {
  bool _openedInitialEdit = false;

  @override
  Widget build(BuildContext context) {
    final audiosAsync = ref.watch(allAudiosForAdminProvider);
    final adminAsync = ref.watch(currentAdminProvider);
    final controller = ref.read(adminControllerProvider);

    // Opens the editor directly when coming from the dashboard table.
    if (!_openedInitialEdit && widget.initialEditAudioId != null) {
      final audios = audiosAsync.valueOrNull;
      if (audios != null) {
        _openedInitialEdit = true;
        final match =
            audios.where((a) => a.id == widget.initialEditAudioId).toList();
        if (match.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              _showEditDialog(context, ref, audio: match.first);
            }
          });
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des audios'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showEditDialog(context, ref),
          ),
        ],
      ),
      body: audiosAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (audios) {
          final admin = adminAsync.valueOrNull;
          final canManage = admin?.canManageAudio ?? false;
          final canHardDelete = admin?.canHardDelete ?? false;

          if (audios.isEmpty) {
            return const Center(child: Text('Aucun audio pour le moment.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: audios.length,
            itemBuilder: (context, index) {
              final audio = audios[index];
              return Card(
                child: ListTile(
                  title: Text(audio.title),
                  subtitle: Text(
                    'Statut : ${audio.status} · ${audio.playCount} écoute${audio.playCount > 1 ? 's' : ''}',
                    style: TextStyle(color: AppTheme.accentOf(context)),
                  ),
                  onTap: canManage
                      ? () => _showEditDialog(context, ref, audio: audio)
                      : null,
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      switch (action) {
                        case 'publish':
                          await controller.publish(audio.id);
                          break;
                        case 'trash':
                          await controller.moveToTrash(audio.id);
                          break;
                        case 'restore':
                          await controller.restore(audio.id);
                          break;
                        case 'delete':
                          final confirmed = await confirmDangerousAction(
                            context,
                            title: 'Supprimer définitivement ?',
                            message:
                                '« ${audio.title} » sera effacé pour de bon, sans '
                                'possibilité de retour. Les auditeurs qui l\'ont déjà '
                                'téléchargé garderont leur copie locale.',
                          );
                          if (confirmed) await controller.hardDelete(audio.id);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      if (canManage && audio.status != AudioStatus.published)
                        const PopupMenuItem(
                            value: 'publish', child: Text('Publier')),
                      if (canManage && audio.status != AudioStatus.trash)
                        const PopupMenuItem(
                            value: 'trash',
                            child: Text('Mettre à la corbeille')),
                      if (canManage && audio.status == AudioStatus.trash)
                        const PopupMenuItem(
                            value: 'restore', child: Text('Restaurer')),
                      if (canHardDelete && audio.status == AudioStatus.trash)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Supprimer définitivement'),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showEditDialog(
    BuildContext context,
    WidgetRef ref, {
    AudioTeaching? audio,
  }) async {
    final titleController = TextEditingController(text: audio?.title ?? '');
    final descriptionController =
        TextEditingController(text: audio?.description ?? '');
    final audioUrlController =
        TextEditingController(text: audio?.audioUrl ?? '');
    var duration = Duration(seconds: audio?.durationSeconds ?? 0);
    final categoriesAsync = ref.read(categoriesProvider);
    var selectedCategoryIds = <String>{...(audio?.categoryIds ?? const [])};
    String? urlError;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title:
                  Text(audio == null ? 'Ajouter un audio' : 'Modifier l’audio'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Titre'),
                    ),
                    TextField(
                      controller: descriptionController,
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                      maxLines: 3,
                    ),
                    TextField(
                      controller: audioUrlController,
                      decoration: InputDecoration(
                        labelText: 'URL audio',
                        helperText:
                            'Lien du fichier déjà présent dans le bucket audio-files',
                        errorText: urlError,
                      ),
                      onChanged: (_) {
                        if (urlError != null) setState(() => urlError = null);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Durée'),
                      subtitle: Text(
                        duration > Duration.zero
                            ? _formatDuration(duration)
                            : 'Non définie',
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: () async {
                        final picked =
                            await _pickDuration(context, initial: duration);
                        if (picked != null) setState(() => duration = picked);
                      },
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Catégories',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    const SizedBox(height: 4),
                    categoriesAsync.when(
                      data: (categories) => Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final c in categories)
                            FilterChip(
                              label: Text(c.name),
                              selected: selectedCategoryIds.contains(c.id),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  selectedCategoryIds.add(c.id);
                                } else {
                                  selectedCategoryIds.remove(c.id);
                                }
                              }),
                            ),
                        ],
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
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
                    final url = audioUrlController.text.trim();
                    final error = validateMediaUrl(url);
                    if (error != null) {
                      setState(() => urlError = error);
                      return;
                    }
                    final controller = ref.read(adminControllerProvider);
                    final durationSeconds = duration.inSeconds;
                    if (audio == null) {
                      final newAudio = AudioTeaching(
                        id: '',
                        title: titleController.text.trim(),
                        description: descriptionController.text.trim(),
                        audioUrl: url,
                        durationSeconds: durationSeconds,
                        status: AudioStatus.draft,
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      );
                      await controller.createAudio(
                        newAudio,
                        categoryIds: selectedCategoryIds.toList(),
                      );
                    } else {
                      await controller.updateAudio(
                        audio.id,
                        {
                          'title': titleController.text.trim(),
                          'description': descriptionController.text.trim(),
                          'audio_url': url,
                          'duration_seconds': durationSeconds,
                        },
                        categoryIds: selectedCategoryIds.toList(),
                      );
                    }
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<Duration?> _pickDuration(BuildContext context,
      {required Duration initial}) {
    var selected = initial;
    return showModalBottomSheet<Duration>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Durée exacte de l’audio',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            SizedBox(
              height: 200,
              child: CupertinoTimerPicker(
                mode: CupertinoTimerPickerMode.hms,
                initialTimerDuration: selected,
                onTimerDurationChanged: (d) => selected = d,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(selected),
                  child: const Text('Valider'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    final parts = <String>[
      if (hours > 0) '${hours}h',
      if (hours > 0 || minutes > 0) '${minutes}min',
      '${seconds}s',
    ];
    return parts.join(' ');
  }
}
