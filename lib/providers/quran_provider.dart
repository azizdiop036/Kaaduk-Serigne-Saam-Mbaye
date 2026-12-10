import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';
import '../core/services/quran_audio_downloads.dart';
import '../core/services/quran_service.dart';
import '../models/quran_ayah.dart';
import '../models/quran_surah.dart';

/// Hafs or Warsh, chosen in the Quran screen and kept on the device.
final quranRiwayaProvider =
    StateProvider<QuranRiwaya>((ref) => LocalStore.quranRiwaya());

final quranSurahListProvider = FutureProvider<List<QuranSurah>>((ref) {
  return QuranService.fetchSurahList(riwaya: ref.watch(quranRiwayaProvider));
});

/// The surah's name for the Mushaf banner, in the riwaya's own spelling.
final quranMushafSurahNameProvider =
    FutureProvider.family<String, int>((ref, surahNumber) {
  return QuranService.mushafSurahName(
      surahNumber, ref.watch(quranRiwayaProvider));
});

final quranSurahAyahsProvider =
    FutureProvider.family<List<QuranAyah>, int>((ref, surahNumber) {
  return QuranService.fetchSurahAyahs(surahNumber,
      riwaya: ref.watch(quranRiwayaProvider));
});

final quranBookmarksRevisionProvider = StateProvider<int>((ref) => 0);

final quranBookmarksProvider = Provider<List<Map>>((ref) {
  ref.watch(quranBookmarksRevisionProvider);
  return LocalStore.allQuranBookmarks();
});

class QuranController {
  QuranController(this._ref);
  final Ref _ref;

  // Bookmarks follow the riwaya being read (its own verse numbers).
  Future<void> toggleBookmark(int surah, int ayah) async {
    await LocalStore.toggleQuranBookmark(
        surah, ayah, _ref.read(quranRiwayaProvider));
    _ref.read(quranBookmarksRevisionProvider.notifier).state++;
  }

  bool isBookmarked(int surah, int ayah) =>
      LocalStore.isQuranBookmarked(surah, ayah, _ref.read(quranRiwayaProvider));
}

final quranControllerProvider = Provider((ref) => QuranController(ref));

/// Bumped when a surah's recitation is downloaded or deleted.
final quranAudioDownloadsRevisionProvider = StateProvider<int>((ref) => 0);

/// Download progress (0–1) by "riwaya:surah". App-wide, so a download
/// continues after leaving the surah.
final quranAudioDownloadProgressProvider =
    StateProvider.family<double?, String>((ref, key) => null);

String quranAudioKey(QuranRiwaya riwaya, int surah) => '${riwaya.name}:$surah';

class QuranAudioDownloadController {
  QuranAudioDownloadController(this._ref);
  final Ref _ref;
  final _cancelTokens = <String, CancelToken>{};

  /// Throws when the download fails (other than by [cancel]).
  Future<void> download(
      QuranRiwaya riwaya, int surah, List<QuranAyah> ayahs) async {
    final key = quranAudioKey(riwaya, surah);
    if (_cancelTokens.containsKey(key)) return;
    final token = _cancelTokens[key] = CancelToken();
    final progress =
        _ref.read(quranAudioDownloadProgressProvider(key).notifier);
    progress.state = 0;
    try {
      await QuranAudioDownloads.download(
        riwaya,
        surah,
        ayahs,
        cancelToken: token,
        onProgress: (p) => progress.state = p,
      );
    } on DioException catch (e) {
      if (!CancelToken.isCancel(e)) rethrow;
    } finally {
      _cancelTokens.remove(key);
      progress.state = null;
      _ref.read(quranAudioDownloadsRevisionProvider.notifier).state++;
    }
  }

  void cancel(QuranRiwaya riwaya, int surah) =>
      _cancelTokens[quranAudioKey(riwaya, surah)]?.cancel();

  Future<void> delete(QuranRiwaya riwaya, int surah) async {
    await QuranAudioDownloads.delete(riwaya, surah);
    _ref.read(quranAudioDownloadsRevisionProvider.notifier).state++;
  }
}

final quranAudioDownloadControllerProvider =
    Provider((ref) => QuranAudioDownloadController(ref));
