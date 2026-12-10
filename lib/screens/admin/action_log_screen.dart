import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../providers/admin_provider.dart';

class ActionLogScreen extends ConsumerWidget {
  const ActionLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(actionLogsProvider);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Journal des actions')),
      body: logsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (logs) {
          if (logs.isEmpty) {
            return const Center(child: Text('Aucune action enregistrée.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: logs.length,
            itemBuilder: (context, index) {
              final log = logs[index];
              return Card(
                child: ListTile(
                  title: Text('${log.action} — ${log.targetType}'),
                  subtitle: Text(
                    '${dateFormat.format(log.createdAt)} · ${log.result}'
                    '${log.targetId != null ? ' · ${log.targetId}' : ''}',
                    style: TextStyle(color: AppTheme.accentOf(context)),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
