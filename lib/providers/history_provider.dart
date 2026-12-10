import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';

final historyRevisionProvider = StateProvider<int>((ref) => 0);

/// autoDispose so the history is re-read each time the screen opens.
final recentHistoryProvider = Provider.autoDispose<List<Map>>((ref) {
  ref.watch(historyRevisionProvider);
  return LocalStore.recentHistory();
});
