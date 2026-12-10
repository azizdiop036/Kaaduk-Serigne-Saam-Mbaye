import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/quran_ayah.dart';
import 'local_store.dart';
import 'quran_service.dart';

/// Offline copies of surah recitations: one file per surah for Warsh, one
/// per verse for Hafs. Files keep their CDN name under
/// quran_audio/<riwaya>/<surah>/, so playback can map a URL to its copy.
class QuranAudioDownloads {
  QuranAudioDownloads._();

  static final Dio _dio = Dio();

  /// Resolved at startup so [uriFor] stays synchronous. Null on the web.
  static String? _root;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      _root = '${(await getApplicationDocumentsDirectory()).path}/quran_audio';
    } catch (_) {}
  }

  static bool get supported => _root != null;

  @visibleForTesting
  static set debugRoot(String? root) => _root = root;

  static String _dir(QuranRiwaya riwaya, int surah) =>
      '$_root/${riwaya.name}/$surah';

  static String _fileName(String url) => Uri.parse(url).pathSegments.last;

  // Set once every file of the surah is on the device (value: total bytes).
  static String _key(QuranRiwaya riwaya, int surah) =>
      'quran_audio_dl:${riwaya.name}:$surah';

  static bool isDownloaded(QuranRiwaya riwaya, int surah) =>
      LocalStore.settings.get(_key(riwaya, surah)) != null;

  static int downloadedBytes(QuranRiwaya riwaya, int surah) =>
      LocalStore.settings.get(_key(riwaya, surah)) as int? ?? 0;

  /// The local copy of [url] when it's on the device, else [url] itself.
  static Uri uriFor(QuranRiwaya riwaya, int surah, String url) {
    if (_root != null) {
      final file = File('${_dir(riwaya, surah)}/${_fileName(url)}');
      if (file.existsSync()) return Uri.file(file.path);
    }
    return Uri.parse(url);
  }

  /// Downloads the surah's recitation, reporting progress from 0 to 1.
  /// Existing files are kept, and each file is written to a temporary name
  /// first so an interrupted download never looks complete.
  static Future<void> download(
    QuranRiwaya riwaya,
    int surah,
    List<QuranAyah> ayahs, {
    required void Function(double progress) onProgress,
    CancelToken? cancelToken,
  }) async {
    final urls = {
      for (final a in ayahs)
        if (a.audioUrl != null) a.audioUrl!
    }.toList();
    final dir = Directory(_dir(riwaya, surah));
    await dir.create(recursive: true);

    var done = 0;
    Future<void> fetch(String url) async {
      final file = File('${dir.path}/${_fileName(url)}');
      if (!await file.exists()) {
        final part = '${file.path}.part';
        await _dio.download(
          url,
          part,
          cancelToken: cancelToken,
          // A single file (Warsh): its own bytes are the progress.
          onReceiveProgress: urls.length == 1
              ? (received, total) {
                  if (total > 0) onProgress(received / total);
                }
              : null,
        );
        await File(part).rename(file.path);
      }
      done++;
      onProgress(done / urls.length);
    }

    // A few verses at a time: faster than one by one on a slow line,
    // without opening hundreds of connections for Al-Baqara.
    final pending = [...urls];
    Future<void> worker() async {
      while (pending.isNotEmpty) {
        await fetch(pending.removeLast());
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);

    var bytes = 0;
    for (final url in urls) {
      bytes += await File('${dir.path}/${_fileName(url)}').length();
    }
    await LocalStore.settings.put(_key(riwaya, surah), bytes);
  }

  static Future<void> delete(QuranRiwaya riwaya, int surah) async {
    await LocalStore.settings.delete(_key(riwaya, surah));
    if (_root == null) return;
    final dir = Directory(_dir(riwaya, surah));
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
