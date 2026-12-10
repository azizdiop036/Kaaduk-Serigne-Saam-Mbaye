import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/confirm_dialog.dart';
import '../../providers/downloads_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/audio_tile.dart';
import '../../core/utils/insets.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 Mo';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} Mo';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloaded = ref.watch(downloadedAudiosProvider);
    final totalBytes = ref.watch(totalDownloadedBytesProvider);
    final playerController = ref.read(playerControllerProvider);
    final downloadsController = ref.read(downloadsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mes téléchargements')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              // Explicit spacing: spaceBetween gives none when the Wrap shrinks.
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('${downloaded.length} audio(s) téléchargé(s)'),
                Text('Espace utilisé : ${_formatBytes(totalBytes)}'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: downloaded.isEmpty
                ? const Center(
                    child: Text('Aucun téléchargement pour le moment.'))
                : ListView.builder(
                    padding: withBottomInset(context, const EdgeInsets.all(12)),
                    itemCount: downloaded.length,
                    itemBuilder: (context, index) {
                      final audio = downloaded[index];
                      return Dismissible(
                        key: ValueKey(audio.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        confirmDismiss: (_) => confirmAction(
                          context,
                          title: 'Supprimer ce téléchargement ?',
                          message:
                              '« ${audio.title} » sera supprimé de votre appareil. '
                              'Vous pourrez le retélécharger tant qu\'il reste disponible.',
                        ),
                        onDismissed: (_) =>
                            downloadsController.remove(audio.id),
                        child: AudioTile(
                          audio: audio,
                          onTap: () => playAndOpen(
                              context, playerController, audio,
                              queue: downloaded),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
