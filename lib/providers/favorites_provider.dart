import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';

/// Incremented when favorites change, to rebuild [favoriteIdsProvider].
final favoritesRevisionProvider = StateProvider<int>((ref) => 0);

final favoriteIdsProvider = Provider<Set<String>>((ref) {
  ref.watch(favoritesRevisionProvider);
  return LocalStore.favoriteIds().toSet();
});

class FavoritesController {
  FavoritesController(this._ref);
  final Ref _ref;

  Future<void> toggle(String audioId) async {
    await LocalStore.toggleFavorite(audioId);
    _ref.read(favoritesRevisionProvider.notifier).state++;
  }

  bool isFavorite(String audioId) => LocalStore.isFavorite(audioId);
}

final favoritesControllerProvider = Provider((ref) => FavoritesController(ref));
