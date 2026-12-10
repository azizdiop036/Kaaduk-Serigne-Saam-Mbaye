import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';
import '../core/services/supabase_service.dart';
import '../core/services/xassida_download_service.dart';
import '../models/xassida.dart';
import 'downloads_provider.dart' show DownloadProgress;

final xassidasProvider = FutureProvider<List<Xassida>>((ref) {
  return SupabaseService.fetchXassidas();
});

final xassidaDownloadsRevisionProvider = StateProvider<int>((ref) => 0);

/// Downloaded Xassida, read from local records. Used when
/// [xassidasProvider] cannot reach the server.
final downloadedXassidasProvider = Provider<List<Xassida>>((ref) {
  ref.watch(xassidaDownloadsRevisionProvider);
  return LocalStore.allXassidaDownloads()
      .map((entry) => Xassida(
            id: entry['xassidaId'] as String,
            title: entry['title'] as String? ?? 'Xassida',
            pdfUrl: '',
            createdAt: DateTime.now(),
          ))
      .toList();
});

final xassidaDownloadProgressProvider =
    StateProvider.family<DownloadProgress?, String>((ref, xassidaId) => null);

final xassidaPinsRevisionProvider = StateProvider<int>((ref) => 0);

class XassidaDownloadsController {
  XassidaDownloadsController(this._ref);
  final Ref _ref;

  Future<void> download(Xassida xassida) async {
    try {
      await XassidaDownloadService.download(
        xassida,
        onProgress: (received, total) {
          _ref
              .read(xassidaDownloadProgressProvider(xassida.id).notifier)
              .state = DownloadProgress(received, total);
        },
      );
      _ref.read(xassidaDownloadsRevisionProvider.notifier).state++;
    } finally {
      // Also on failure, so the download can be retried.
      _ref.read(xassidaDownloadProgressProvider(xassida.id).notifier).state =
          null;
    }
  }

  Future<void> remove(String xassidaId) async {
    await XassidaDownloadService.deleteDownload(xassidaId);
    _ref.read(xassidaDownloadsRevisionProvider.notifier).state++;
  }

  Future<void> togglePin(String xassidaId) async {
    await LocalStore.toggleXassidaPin(xassidaId);
    _ref.read(xassidaPinsRevisionProvider.notifier).state++;
  }
}

final xassidaDownloadsControllerProvider =
    Provider((ref) => XassidaDownloadsController(ref));
