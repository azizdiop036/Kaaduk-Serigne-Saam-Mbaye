import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:kaaduk_serigne_saam_mbaye/core/services/local_store.dart';
import 'package:kaaduk_serigne_saam_mbaye/core/services/quran_audio_downloads.dart';
import 'package:kaaduk_serigne_saam_mbaye/core/services/quran_service.dart';

/// Downloads a short surah recitation (requires network) in both
/// riwayat, checks local playback, then deletes the files.
void main() {
  late Directory tmp;

  setUpAll(() async {
    // Needed for rootBundle; HTTP requests stay real.
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    tmp = await Directory.systemTemp.createTemp('quran_dl');
    Hive.init(tmp.path);
    LocalStore.settings = await Hive.openBox<dynamic>('settings');
    QuranAudioDownloads.debugRoot = '${tmp.path}/quran_audio';
  });

  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  for (final riwaya in QuranRiwaya.values) {
    test('${riwaya.label} : Al-Kawthar téléchargée puis supprimée', () async {
      final ayahs = await QuranService.fetchSurahAyahs(108, riwaya: riwaya);
      final url = ayahs.first.audioUrl!;
      expect(QuranAudioDownloads.uriFor(riwaya, 108, url).scheme, 'https');

      final progress = <double>[];
      await QuranAudioDownloads.download(riwaya, 108, ayahs,
          onProgress: progress.add);

      expect(progress.last, 1.0);
      expect(QuranAudioDownloads.isDownloaded(riwaya, 108), isTrue);
      expect(
          QuranAudioDownloads.downloadedBytes(riwaya, 108), greaterThan(10000));
      for (final ayah in ayahs) {
        final uri = QuranAudioDownloads.uriFor(riwaya, 108, ayah.audioUrl!);
        expect(uri.scheme, 'file');
        expect(File.fromUri(uri).lengthSync(), greaterThan(1000));
      }
      // No temporary file left behind.
      expect(
        Directory('${tmp.path}/quran_audio/${riwaya.name}/108')
            .listSync()
            .where((f) => f.path.endsWith('.part')),
        isEmpty,
      );
      expect(QuranAudioDownloads.downloadedBytes(riwaya, 108), greaterThan(0));

      await QuranAudioDownloads.delete(riwaya, 108);
      expect(QuranAudioDownloads.isDownloaded(riwaya, 108), isFalse);
      expect(QuranAudioDownloads.uriFor(riwaya, 108, url).scheme, 'https');
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
