import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';
import '../core/services/supabase_service.dart';
import '../models/announcement.dart';
import '../models/audio_teaching.dart';
import '../models/category.dart';
import '../models/series.dart';

final categoriesProvider = FutureProvider<List<Category>>((ref) {
  return SupabaseService.fetchCategories();
});

final announcementsProvider = FutureProvider<List<Announcement>>((ref) {
  return SupabaseService.fetchAnnouncements();
});

final seriesProvider = FutureProvider<List<AudioSeries>>((ref) {
  return SupabaseService.fetchSeries();
});

final publishedAudiosProvider = FutureProvider<List<AudioTeaching>>((ref) {
  return SupabaseService.fetchPublishedAudios();
});

final mostPlayedAudiosProvider = FutureProvider<List<AudioTeaching>>((ref) {
  return SupabaseService.fetchMostPlayedAudios();
});

/// "Recommandé pour vous", computed on the device from favorites and
/// history, which never leave it. Suggests unplayed teachings from the
/// most listened categories, or the newest ones on a fresh install.
final recommendedAudiosProvider = Provider<List<AudioTeaching>>((ref) {
  // valueOrNull: `.value` would rethrow when offline.
  final audios = ref.watch(publishedAudiosProvider).valueOrNull;
  if (audios == null || audios.isEmpty) return const [];

  final signalIds = <String>{
    ...LocalStore.history.keys.cast<String>(),
    ...LocalStore.favoriteIds(),
  };
  final byId = {for (final a in audios) a.id: a};

  final categoryTally = <String, int>{};
  for (final id in signalIds) {
    final categoryId = byId[id]?.categoryId;
    if (categoryId != null) {
      categoryTally[categoryId] = (categoryTally[categoryId] ?? 0) + 1;
    }
  }

  final candidates = audios.where((a) => !signalIds.contains(a.id)).toList();

  if (categoryTally.isEmpty) {
    candidates.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return candidates.take(6).toList();
  }

  final rankedCategories = categoryTally.keys.toList()
    ..sort((a, b) => categoryTally[b]!.compareTo(categoryTally[a]!));

  candidates.sort((a, b) {
    final rankA = rankedCategories.indexOf(a.categoryId ?? '');
    final rankB = rankedCategories.indexOf(b.categoryId ?? '');
    final normA = rankA == -1 ? rankedCategories.length : rankA;
    final normB = rankB == -1 ? rankedCategories.length : rankB;
    if (normA != normB) return normA.compareTo(normB);
    return b.playCount.compareTo(a.playCount);
  });

  return candidates.take(6).toList();
});

class SearchFilters {
  final String? query;
  final String? categoryId;
  final int? maxDurationSeconds;

  const SearchFilters({this.query, this.categoryId, this.maxDurationSeconds});

  SearchFilters copyWith({
    String? query,
    String? categoryId,
    int? maxDurationSeconds,
    bool clearCategory = false,
    bool clearDuration = false,
  }) {
    return SearchFilters(
      query: query ?? this.query,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      maxDurationSeconds: clearDuration
          ? null
          : (maxDurationSeconds ?? this.maxDurationSeconds),
    );
  }
}

final searchFiltersProvider =
    StateProvider<SearchFilters>((ref) => const SearchFilters());

final searchResultsProvider = FutureProvider<List<AudioTeaching>>((ref) {
  final filters = ref.watch(searchFiltersProvider);
  return SupabaseService.searchAudios(
    query: filters.query,
    categoryId: filters.categoryId,
    maxDurationSeconds: filters.maxDurationSeconds,
  );
});
