import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../core/utils/url_validation.dart';
import '../../models/xassida.dart';
import '../../providers/admin_provider.dart';
import '../../providers/xassidas_provider.dart';
import 'admin_confirm.dart';

class ManageXassidaScreen extends ConsumerWidget {
  const ManageXassidaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final xassidasAsync = ref.watch(xassidasProvider);
    final controller = ref.read(adminControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des Xassida'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showEditor(context, ref),
          ),
        ],
      ),
      body: xassidasAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (xassidas) {
          if (xassidas.isEmpty) {
            return const Center(child: Text('Aucun xassida pour le moment.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: xassidas.length,
            itemBuilder: (context, index) {
              final xassida = xassidas[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(xassida.title),
                  subtitle: Text(
                    xassida.pdfUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppTheme.accentOf(context)),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Modifier',
                        onPressed: () =>
                            _showEditor(context, ref, existing: xassida),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Supprimer',
                        onPressed: () async {
                          final confirmed = await confirmDangerousAction(
                            context,
                            title: 'Supprimer ce xassida ?',
                            message:
                                '« ${xassida.title} » sera définitivement supprimé. '
                                'Les exemplaires déjà téléchargés par des auditeurs '
                                'resteront disponibles sur leur appareil, mais plus '
                                'personne ne pourra le télécharger depuis l\'app.',
                          );
                          if (confirmed) {
                            await controller.deleteXassida(xassida.id);
                          }
                        },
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

  Future<void> _showEditor(BuildContext context, WidgetRef ref,
      {Xassida? existing}) async {
    final titleController = TextEditingController(text: existing?.title ?? '');
    final urlController = TextEditingController(text: existing?.pdfUrl ?? '');
    String? urlError;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
              existing == null ? 'Nouveau Xassida' : 'Modifier le Xassida'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Titre'),
              ),
              TextField(
                controller: urlController,
                decoration: InputDecoration(
                  labelText: 'URL du PDF',
                  helperText:
                      'Lien du fichier déjà présent dans le bucket documents',
                  errorText: urlError,
                ),
                onChanged: (_) {
                  if (urlError != null) setState(() => urlError = null);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                final title = titleController.text.trim();
                final url = urlController.text.trim();
                if (title.isEmpty) return;
                final error = validateMediaUrl(url);
                if (error != null) {
                  setState(() => urlError = error);
                  return;
                }
                final controller = ref.read(adminControllerProvider);
                if (existing == null) {
                  await controller.createXassida(
                    Xassida(
                      id: '',
                      title: title,
                      pdfUrl: url,
                      createdAt: DateTime.now(),
                    ),
                  );
                } else {
                  await controller.updateXassida(existing.id, {
                    'title': title,
                    'pdf_url': url,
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
