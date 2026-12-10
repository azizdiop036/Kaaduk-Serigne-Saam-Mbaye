import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/audio_teaching.dart';
import 'local_store.dart';

/// Downloads audio files for offline listening and tracks them in
/// [LocalStore]. Deleting a download only removes the local copy.
class DownloadService {
  DownloadService._();

  static final Dio _dio = Dio();

  static Future<String> _targetPath(AudioTeaching audio) async {
    final dir = await getApplicationDocumentsDirectory();
    final downloadsDir = Directory('${dir.path}/downloads');
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }
    final extension = audio.audioUrl.split('.').last.split('?').first;
    return '${downloadsDir.path}/${audio.id}.$extension';
  }

  static Future<void> download(
    AudioTeaching audio, {
    void Function(int received, int total)? onProgress,
  }) async {
    final path = await _targetPath(audio);
    await _dio.download(
      audio.audioUrl,
      path,
      onReceiveProgress: onProgress,
    );
    final file = File(path);
    final size = await file.length();
    await LocalStore.saveDownload(
      audioId: audio.id,
      localPath: path,
      fileSizeBytes: size,
      title: audio.title,
      audioUrl: audio.audioUrl,
      durationSeconds: audio.durationSeconds,
      imageUrl: audio.imageUrl,
      categoryIds: audio.categoryIds,
    );
  }

  static Future<void> deleteDownload(String audioId) async {
    final entry = LocalStore.downloadFor(audioId);
    if (entry != null) {
      final file = File(entry['localPath'] as String);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await LocalStore.removeDownload(audioId);
  }

  static String? localPathFor(String audioId) {
    final entry = LocalStore.downloadFor(audioId);
    return entry?['localPath'] as String?;
  }

  static bool isDownloaded(String audioId) => LocalStore.isDownloaded(audioId);

  static int totalUsedBytes() => LocalStore.totalDownloadedBytes();
}
