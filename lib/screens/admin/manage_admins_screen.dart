import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../providers/admin_provider.dart';
import 'admin_confirm.dart';

class ManageAdminsScreen extends ConsumerWidget {
  const ManageAdminsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminsAsync = ref.watch(adminsListProvider);
    final controller = ref.read(adminControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des administrateurs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showAddAdminDialog(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Créez d’abord le compte utilisateur dans Supabase Auth (email/mot de '
              'passe), puis utilisez le "+" ci-dessus pour le relier à un rôle avec son '
              'identifiant utilisateur (UID). Depuis cet écran, vous pouvez ensuite '
              'activer, bloquer ou désactiver un administrateur existant.',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.accentOf(context),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: adminsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
              data: (admins) => ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: admins.length,
                itemBuilder: (context, index) {
                  final admin = admins[index];
                  return Card(
                    child: ListTile(
                      title: Text(admin.displayName),
                      subtitle: Text(
                        _roleLabel(admin.role),
                        style: TextStyle(color: AppTheme.accentOf(context)),
                      ),
                      trailing: admin.role == AdminRoles.principal
                          ? const Chip(label: Text('Principal'))
                          : Switch(
                              value: admin.active,
                              onChanged: (value) async {
                                if (!value) {
                                  final confirmed =
                                      await confirmDangerousAction(
                                    context,
                                    title: 'Désactiver cet administrateur ?',
                                    message:
                                        '« ${admin.displayName} » ne pourra plus se '
                                        'connecter à l\'espace admin tant qu\'il n\'est '
                                        'pas réactivé.',
                                    confirmLabel: 'Désactiver',
                                  );
                                  if (!confirmed) return;
                                }
                                controller.setAdminActive(admin.id, value);
                              },
                            ),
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

  String _roleLabel(String role) {
    switch (role) {
      case AdminRoles.principal:
        return 'Administrateur principal';
      case AdminRoles.adminAudio:
        return 'Sous-administrateur Audio';
      case AdminRoles.adminTranscription:
        return 'Sous-administrateur Transcription';
      default:
        return role;
    }
  }

  Future<void> _showAddAdminDialog(BuildContext context, WidgetRef ref) async {
    final uidController = TextEditingController();
    final nameController = TextEditingController();
    String role = AdminRoles.adminAudio;
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Ajouter un administrateur'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Le compte utilisateur doit déjà exister dans Supabase Auth '
                      '(Authentication → Users). Copiez son UID ci-dessous.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.accentOf(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: uidController,
                      decoration: const InputDecoration(
                        labelText: 'UID utilisateur (Supabase Auth)',
                      ),
                    ),
                    TextField(
                      controller: nameController,
                      decoration:
                          const InputDecoration(labelText: 'Nom affiché'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Rôle'),
                      items: const [
                        DropdownMenuItem(
                          value: AdminRoles.adminAudio,
                          child: Text('Sous-administrateur Audio',
                              overflow: TextOverflow.ellipsis),
                        ),
                        DropdownMenuItem(
                          value: AdminRoles.adminTranscription,
                          child: Text(
                            'Sous-administrateur Transcription',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(() => role = value!),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      Text(errorText!,
                          style: const TextStyle(color: Colors.red)),
                    ],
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
                    final uid = uidController.text.trim();
                    final name = nameController.text.trim();
                    if (uid.isEmpty || name.isEmpty) {
                      setState(() => errorText = 'UID et nom sont requis.');
                      return;
                    }
                    try {
                      await ref.read(adminControllerProvider).createAdmin(
                            userId: uid,
                            displayName: name,
                            role: role,
                          );
                      if (context.mounted) Navigator.of(context).pop();
                    } catch (e) {
                      setState(() => errorText = friendlyErrorMessage(e));
                    }
                  },
                  child: const Text('Ajouter'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
