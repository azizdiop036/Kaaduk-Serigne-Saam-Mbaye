import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';
import '../core/services/supabase_service.dart';
import '../models/biography_series.dart';

// autoDispose so that each visit fetches the latest version.

/// Emits the copy saved on the device first, then the server value.
Stream<String?> _cachedSetting(String key) async* {
  final cacheKey = 'cached_setting_$key';
  final cached = LocalStore.settings.get(cacheKey) as String?;
  final hasCache = LocalStore.settings.containsKey(cacheKey);
  if (hasCache) yield cached;
  try {
    final fresh = await SupabaseService.fetchSetting(key)
        .timeout(const Duration(seconds: 10));
    await LocalStore.settings.put(cacheKey, fresh);
    if (!hasCache || fresh != cached) yield fresh;
  } catch (_) {
    // Offline or slow: the saved copy stays on screen.
    if (!hasCache) rethrow;
  }
}

final biographyTextProvider = StreamProvider.autoDispose<String?>((ref) {
  return _cachedSetting('biography_text');
});

final biographySubtitleProvider = StreamProvider.autoDispose<String?>((ref) {
  return _cachedSetting('biography_subtitle');
});

final biographyTeachingsLabelProvider =
    StreamProvider.autoDispose<String?>((ref) {
  return _cachedSetting('biography_teachings_label');
});

final biographySeriesLabelProvider = StreamProvider.autoDispose<String?>((ref) {
  return _cachedSetting('biography_series_label');
});

/// Newline-separated timeline entries, stored as a single settings string.
final biographyChronologyProvider = StreamProvider.autoDispose<String?>((ref) {
  return _cachedSetting('biography_chronology');
});

final biographyPhotoArchivesProvider =
    StreamProvider.autoDispose<String?>((ref) {
  return _cachedSetting('biography_photo_archives_count');
});

/// The biography's chapters ("séries"), in display order.
final biographySeriesProvider =
    StreamProvider.autoDispose<List<BiographySeries>>((ref) {
  return _cachedSetting('biography_series').map(BiographySeries.decodeList);
});

/// Server value only, for the admin form, so a stale local copy never
/// overwrites a newer edit.
final freshSettingProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, key) {
  return SupabaseService.fetchSetting(key);
});
