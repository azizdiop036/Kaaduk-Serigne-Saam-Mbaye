import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../providers/notifications_provider.dart';

class ManageNotificationsScreen extends ConsumerStatefulWidget {
  const ManageNotificationsScreen({super.key});

  @override
  ConsumerState<ManageNotificationsScreen> createState() =>
      _ManageNotificationsScreenState();
}

class _ManageNotificationsScreenState
    extends ConsumerState<ManageNotificationsScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _linkController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    final link = _linkController.text.trim();
    if (title.isEmpty || body.isEmpty) return;
    if (link.isNotEmpty && !(Uri.tryParse(link)?.hasScheme ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Lien invalide : il doit commencer par https://')),
      );
      return;
    }
    setState(() => _sending = true);
    await ref
        .read(notificationsControllerProvider)
        .send(title: title, body: body, linkUrl: link.isEmpty ? null : link);
    _titleController.clear();
    _bodyController.clear();
    _linkController.clear();
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Titre'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bodyController,
                  decoration: const InputDecoration(labelText: 'Message'),
                  maxLines: 3,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _linkController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Lien (facultatif)',
                    hintText: 'https://…',
                    helperText:
                        "Ouvert quand l'utilisateur touche la notification",
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.shop_outlined, size: 18),
                    // Opens the Play Store on Android and the App Store on
                    // iPhone (see NotificationService.linkForThisPlatform).
                    label: const Text("Lien de mise à jour de l'app"),
                    onPressed: () =>
                        _linkController.text = AppConstants.playStoreUrl,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.send),
                  label: Text(_sending ? 'Envoi…' : 'Envoyer'),
                  onPressed: _sending ? null : _send,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: notificationsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
              data: (notifications) => ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  final n = notifications[index];
                  return ListTile(
                    title: Text(n.title),
                    subtitle: Text(n.linkUrl == null
                        ? n.body
                        : NotificationService.isStoreLink(n.linkUrl)
                            ? "${n.body}\nLien : mise à jour de l'app"
                            : '${n.body}\nLien : ${n.linkUrl}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          dateFormat.format(n.createdAt),
                          style: TextStyle(
                              fontSize: 11, color: AppTheme.accentOf(context)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          tooltip: 'Supprimer',
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text(
                                    'Supprimer cette notification ?'),
                                content: Text(n.title),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(false),
                                    child: const Text('Annuler'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(true),
                                    child: const Text('Supprimer'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true) {
                              await ref
                                  .read(notificationsControllerProvider)
                                  .delete(n.id);
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
