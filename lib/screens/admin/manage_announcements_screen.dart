import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../models/announcement.dart';
import '../../providers/admin_provider.dart';

class ManageAnnouncementsScreen extends ConsumerWidget {
  const ManageAnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcementsAsync = ref.watch(allAnnouncementsForAdminProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des annonces'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showEditor(context, ref),
          ),
        ],
      ),
      body: announcementsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (announcements) {
          if (announcements.isEmpty) {
            return const Center(child: Text('Aucune annonce pour le moment.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: announcements.length,
            itemBuilder: (context, index) {
              final a = announcements[index];
              return Card(
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: a.imageUrl != null
                          ? CachedNetworkImage(
                              imageUrl: a.imageUrl!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) =>
                                  const Icon(Icons.campaign_outlined),
                            )
                          : const Icon(Icons.campaign_outlined),
                    ),
                  ),
                  title: Text(a.title),
                  subtitle: Text(
                    '${a.isActive ? "Active" : "Masquée"} · ordre ${a.sortOrder}',
                    style: TextStyle(
                        color: AppTheme.accentOf(context), fontSize: 12),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: a.isActive,
                        onChanged: (v) => ref
                            .read(adminControllerProvider)
                            .updateAnnouncement(a.id, {'is_active': v}),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        tooltip: 'Modifier',
                        onPressed: () => _showEditor(context, ref, existing: a),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        tooltip: 'Supprimer',
                        onPressed: () => _confirmDelete(context, ref, a),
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

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Announcement a) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette annonce ?'),
        content: Text(a.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(adminControllerProvider).deleteAnnouncement(a.id);
    }
  }

  Future<void> _showEditor(BuildContext context, WidgetRef ref,
      {Announcement? existing}) async {
    final titleController = TextEditingController(text: existing?.title ?? '');
    final descriptionController =
        TextEditingController(text: existing?.description ?? '');
    final imageUrlController =
        TextEditingController(text: existing?.imageUrl ?? '');
    final linkUrlController =
        TextEditingController(text: existing?.linkUrl ?? '');
    final linkLabelController =
        TextEditingController(text: existing?.linkLabel ?? 'En savoir plus');
    final sortOrderController =
        TextEditingController(text: '${existing?.sortOrder ?? 0}');
    var isActive = existing?.isActive ?? true;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
              existing == null ? 'Nouvelle annonce' : 'Modifier l\'annonce'),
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
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 3,
                ),
                TextField(
                  controller: imageUrlController,
                  decoration: const InputDecoration(
                    labelText: 'URL de l\'image/logo (optionnel)',
                  ),
                ),
                TextField(
                  controller: linkUrlController,
                  decoration: const InputDecoration(
                    labelText: 'Lien (optionnel)',
                    hintText: 'https://...',
                  ),
                ),
                TextField(
                  controller: linkLabelController,
                  decoration: const InputDecoration(labelText: 'Texte du lien'),
                ),
                TextField(
                  controller: sortOrderController,
                  decoration:
                      const InputDecoration(labelText: 'Ordre d\'affichage'),
                  keyboardType: TextInputType.number,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active (visible sur l\'accueil)'),
                  value: isActive,
                  onChanged: (v) => setState(() => isActive = v),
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
                final title = titleController.text.trim();
                final description = descriptionController.text.trim();
                if (title.isEmpty || description.isEmpty) return;
                final imageUrl = imageUrlController.text.trim();
                final linkUrl = linkUrlController.text.trim();
                final linkLabel = linkLabelController.text.trim();
                final sortOrder =
                    int.tryParse(sortOrderController.text.trim()) ?? 0;

                final controller = ref.read(adminControllerProvider);
                if (existing == null) {
                  await controller.createAnnouncement(Announcement(
                    id: '',
                    title: title,
                    description: description,
                    imageUrl: imageUrl.isEmpty ? null : imageUrl,
                    linkUrl: linkUrl.isEmpty ? null : linkUrl,
                    linkLabel: linkLabel.isEmpty ? 'En savoir plus' : linkLabel,
                    isActive: isActive,
                    sortOrder: sortOrder,
                    createdAt: DateTime.now(),
                  ));
                } else {
                  await controller.updateAnnouncement(existing.id, {
                    'title': title,
                    'description': description,
                    'image_url': imageUrl.isEmpty ? null : imageUrl,
                    'link_url': linkUrl.isEmpty ? null : linkUrl,
                    'link_label':
                        linkLabel.isEmpty ? 'En savoir plus' : linkLabel,
                    'is_active': isActive,
                    'sort_order': sortOrder,
                  });
                }
                if (context.mounted) Navigator.of(context).pop();
              },
              child: Text(existing == null ? 'Ajouter' : 'Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
