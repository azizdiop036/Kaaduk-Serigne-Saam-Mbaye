import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/error_messages.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/audio_tile.dart';
import '../../widgets/category_chip.dart';
import '../../core/utils/insets.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();

  static const _durationOptions = <String, int?>{
    'Toutes durées': null,
    '< 15 min': 15 * 60,
    '< 30 min': 30 * 60,
    '< 1 h': 60 * 60,
  };

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _updateQuery(String value) {
    final current = ref.read(searchFiltersProvider);
    ref.read(searchFiltersProvider.notifier).state =
        current.copyWith(query: value);
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(searchFiltersProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final resultsAsync = ref.watch(searchResultsProvider);
    final playerController = ref.read(playerControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Recherche')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              onChanged: _updateQuery,
              decoration: const InputDecoration(
                hintText: 'Rechercher par titre ou thème…',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          categoriesAsync.when(
            data: (categories) => SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  CategoryChip(
                    label: 'Toutes catégories',
                    selected: filters.categoryId == null,
                    onTap: () => ref
                        .read(searchFiltersProvider.notifier)
                        .state = filters.copyWith(clearCategory: true),
                  ),
                  ...categories.map(
                    (c) => CategoryChip(
                      label: c.name,
                      selected: filters.categoryId == c.id,
                      onTap: () => ref
                          .read(searchFiltersProvider.notifier)
                          .state = filters.copyWith(categoryId: c.id),
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const SizedBox(height: 44),
            error: (_, __) => const SizedBox(height: 44),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _durationOptions.entries.map((entry) {
                final selected = filters.maxDurationSeconds == entry.value;
                return CategoryChip(
                  label: entry.key,
                  selected: selected,
                  onTap: () {
                    final notifier = ref.read(searchFiltersProvider.notifier);
                    if (entry.value == null) {
                      notifier.state = filters.copyWith(clearDuration: true);
                    } else {
                      notifier.state =
                          filters.copyWith(maxDurationSeconds: entry.value);
                    }
                  },
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: resultsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
              data: (results) {
                if (results.isEmpty) {
                  return const Center(child: Text('Aucun résultat.'));
                }
                return ListView.builder(
                  padding: withBottomInset(context, const EdgeInsets.all(12)),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final audio = results[index];
                    return AudioTile(
                      audio: audio,
                      onTap: () => playAndOpen(context, playerController, audio,
                          queue: results),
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
