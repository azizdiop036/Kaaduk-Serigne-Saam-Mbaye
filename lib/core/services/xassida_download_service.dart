import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/xassida.dart';
import 'local_store.dart';

/// Downloads Xassida PDFs for offline reading, like [DownloadService] does
/// for audio.
class XassidaDownloadService {
  XassidaDownloadService._();

  static final Dio _dio = Dio();

  static Future<String> _targetPath(Xassida xassida) async {
    final dir = await getApplicationDocumentsDirectory();
    final downloadsDir = Directory('${dir.path}/xassida_downloads');
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }
    final extension = xassida.pdfUrl.split('.').last.split('?').first;
    return '${downloadsDir.path}/${xassida.id}.$extension';
  }

  static Future<void> download(
    Xassida xassida, {
    void Function(int received, int total)? onProgress,
  }) async {
    final path = await _targetPath(xassida);
    await _dio.download(
      xassida.pdfUrl,
      path,
      onReceiveProgress: onProgress,
    );
    final file = File(path);
    final size = await file.length();
    await LocalStore.saveXassidaDownload(
      xassidaId: xassida.id,
      localPath: path,
      fileSizeBytes: size,
      title: xassida.title,
    );
  }

  static Future<void> deleteDownload(String xassidaId) async {
    final entry = LocalStore.xassidaDownloadFor(xassidaId);
    if (entry != null) {
      final file = File(entry['localPath'] as String);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await LocalStore.removeXassidaDownload(xassidaId);
  }

  static String? localPathFor(String xassidaId) {
    final entry = LocalStore.xassidaDownloadFor(xassidaId);
    return entry?['localPath'] as String?;
  }

  static bool isDownloaded(String xassidaId) =>
      LocalStore.isXassidaDownloaded(xassidaId);
}
