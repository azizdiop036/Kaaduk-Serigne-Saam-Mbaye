import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/error_messages.dart';
import '../../models/audio_teaching.dart';
import '../../providers/history_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/audio_tile.dart';
import '../../core/utils/insets.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(recentHistoryProvider);
    final audiosAsync = ref.watch(publishedAudiosProvider);
    final playerController = ref.read(playerControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Historique d’écoute')),
      body: audiosAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (audios) {
          final byId = {for (final a in audios) a.id: a};
          final entries = history
              .map((h) => byId[h['audioId']])
              .whereType<AudioTeaching>()
              .toList();
          if (entries.isEmpty) {
            return const Center(
                child: Text('Aucun historique pour le moment.'));
          }
          return ListView.builder(
            padding: withBottomInset(context, const EdgeInsets.all(12)),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final audio = entries[index];
              return AudioTile(
                audio: audio,
                onTap: () => playAndOpen(context, playerController, audio,
                    queue: entries),
              );
            },
          );
        },
      ),
    );
  }
}
