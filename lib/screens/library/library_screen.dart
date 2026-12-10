import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/utils/audio_sort.dart';
import '../../core/utils/error_messages.dart';
import '../../providers/downloads_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/audio_tile.dart';
import '../../widgets/category_chip.dart';
import '../../widgets/offline_audio_list.dart';

final _selectedCategoryProvider = StateProvider<String?>((ref) => null);

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final audiosAsync = ref.watch(publishedAudiosProvider);
    final selectedCategory = ref.watch(_selectedCategoryProvider);
    final playerController = ref.read(playerControllerProvider);
    final downloadedAudios = ref.watch(downloadedAudiosProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Audios'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: Column(
        children: [
          categoriesAsync.when(
            data: (categories) => SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  CategoryChip(
                    label: 'Toutes',
                    selected: selectedCategory == null,
                    onTap: () => ref
                        .read(_selectedCategoryProvider.notifier)
                        .state = null,
                  ),
                  ...categories.map(
                    (c) => CategoryChip(
                      label: c.name,
                      selected: selectedCategory == c.id,
                      onTap: () => ref
                          .read(_selectedCategoryProvider.notifier)
                          .state = c.id,
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const SizedBox(height: 48),
            error: (_, __) => const SizedBox(height: 48),
          ),
          Expanded(
            child: audiosAsync.when(
              // Downloaded teachings are shown while the list loads.
              loading: () => downloadedAudios.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      children: [
                        const LinearProgressIndicator(minHeight: 2),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                            children: [
                              for (final audio in downloadedAudios)
                                AudioTile(
                                  audio: audio,
                                  onTap: () => playAndOpen(
                                    context,
                                    playerController,
                                    audio,
                                    queue: downloadedAudios,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
              error: (err, _) => downloadedAudios.isEmpty
                  ? Center(child: Text(friendlyErrorMessage(err)))
                  : OfflineAudioList(
                      audios: downloadedAudios,
                      onTapAudio: (audio) => playAndOpen(
                          context, playerController, audio,
                          queue: downloadedAudios),
                    ),
              data: (audios) {
                final filtered = sortAudiosByPublicationOrder(
                  selectedCategory == null
                      ? audios
                      : audios
                          .where(
                              (a) => a.categoryIds.contains(selectedCategory))
                          .toList(),
                );
                if (filtered.isEmpty) {
                  return const Center(
                      child: Text('Aucun enseignement dans cette catégorie.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: filtered.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                        child: Text(
                          '${filtered.length} enseignement${filtered.length > 1 ? 's' : ''}',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: AppTheme.accentOf(context),
                                    letterSpacing: 0.3,
                                  ),
                        ),
                      );
                    }
                    final audio = filtered[index - 1];
                    return AudioTile(
                      audio: audio,
                      onTap: () => playAndOpen(context, playerController, audio,
                          queue: filtered),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
