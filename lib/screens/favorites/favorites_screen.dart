import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/utils/error_messages.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/audio_tile.dart';
import '../../core/utils/insets.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoriteIds = ref.watch(favoriteIdsProvider);
    final audiosAsync = ref.watch(publishedAudiosProvider);
    final playerController = ref.read(playerControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favoris'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Historique',
            onPressed: () => context.push('/history'),
          ),
        ],
      ),
      body: audiosAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (audios) {
          final favorites =
              audios.where((a) => favoriteIds.contains(a.id)).toList();
          if (favorites.isEmpty) {
            return const Center(
                child: Text('Aucun enseignement favori pour le moment.'));
          }
          return ListView.builder(
            padding: withBottomInset(context, const EdgeInsets.all(12)),
            itemCount: favorites.length,
            itemBuilder: (context, index) {
              final audio = favorites[index];
              return AudioTile(
                audio: audio,
                onTap: () => playAndOpen(context, playerController, audio,
                    queue: favorites),
              );
            },
          );
        },
      ),
    );
  }
}
