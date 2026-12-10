import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/download_service.dart';
import '../core/services/local_store.dart';
import '../models/audio_teaching.dart';

final downloadsRevisionProvider = StateProvider<int>((ref) => 0);

final downloadedEntriesProvider = Provider<List<Map>>((ref) {
  ref.watch(downloadsRevisionProvider);
  return LocalStore.allDownloads();
});

final totalDownloadedBytesProvider = Provider<int>((ref) {
  ref.watch(downloadsRevisionProvider);
  return DownloadService.totalUsedBytes();
});

/// Downloaded teachings, rebuilt from local records so they work offline.
final downloadedAudiosProvider = Provider<List<AudioTeaching>>((ref) {
  final entries = ref.watch(downloadedEntriesProvider);
  return entries.map(AudioTeaching.fromDownloadEntry).toList();
});

class DownloadProgress {
  final int received;
  final int total;
  const DownloadProgress(this.received, this.total);
  double get fraction => total <= 0 ? 0 : received / total;
}

final downloadProgressProvider =
    StateProvider.family<DownloadProgress?, String>((ref, audioId) => null);

class DownloadsController {
  DownloadsController(this._ref);
  final Ref _ref;

  Future<void> download(AudioTeaching audio) async {
    await DownloadService.download(
      audio,
      onProgress: (received, total) {
        _ref.read(downloadProgressProvider(audio.id).notifier).state =
            DownloadProgress(received, total);
      },
    );
    _ref.read(downloadProgressProvider(audio.id).notifier).state = null;
    _ref.read(downloadsRevisionProvider.notifier).state++;
  }

  Future<void> remove(String audioId) async {
    await DownloadService.deleteDownload(audioId);
    _ref.read(downloadsRevisionProvider.notifier).state++;
  }
}

final downloadsControllerProvider = Provider((ref) => DownloadsController(ref));
