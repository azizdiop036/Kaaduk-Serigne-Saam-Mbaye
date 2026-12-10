import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaaduk_serigne_saam_mbaye/core/services/quran_service.dart';
import 'package:kaaduk_serigne_saam_mbaye/core/theme.dart';
import 'package:kaaduk_serigne_saam_mbaye/screens/quran/mushaf_view.dart';

/// Lays out the Mushaf view on small and large screens, with enlarged
/// system text, for both riwayat, and checks for layout errors.
/// MUSHAF_GOLDENS=1 flutter test --update-goldens test/mushaf_layout_test.dart
/// also writes screenshots (test/goldens/) to look at.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goldens = Platform.environment['MUSHAF_GOLDENS'] == '1';

  setUpAll(() async {
    for (final (family, asset) in [
      ('AmiriQuran', 'assets/fonts/AmiriQuran-Regular.ttf'),
      ('KFGQPCWarsh', 'assets/fonts/KFGQPC-Warsh-Uthmanic.ttf'),
      ('Roboto', 'assets/fonts/AmiriQuran-Regular.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });

  const screens = {
    'petit': Size(320, 568),
    'moyen': Size(360, 740),
    'grand': Size(412, 915),
    'tablette': Size(800, 1280),
  };

  for (final riwaya in QuranRiwaya.values) {
    for (final surah in [1, 2, 108]) {
      for (final entry in screens.entries) {
        for (final scale in [1.0, 1.5]) {
          testWidgets(
              '${riwaya.label} sourate $surah, ${entry.key}, texte x$scale',
              (tester) async {
            final ayahs = (await tester.runAsync(
              () => QuranService.fetchSurahAyahs(surah, riwaya: riwaya),
            ))!;
            final name = (await tester.runAsync(
              () => QuranService.mushafSurahName(surah, riwaya),
            ))!;
            tester.view.physicalSize = entry.value * 2;
            tester.view.devicePixelRatio = 2;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(_app(
              scale: scale,
              child: MushafView(
                surahNumber: surah,
                surahName: name,
                ayahs: ayahs,
                highlightedAyah: 2,
                initialAyah: null,
                isBookmarked: (n) => n == 3,
                onAyahTap: (_) {},
                footer: const SizedBox(height: 40),
                basmala:
                    surah == 9 || (surah == 1 && riwaya == QuranRiwaya.hafs)
                        ? null
                        : QuranService.basmala(riwaya),
                fontFamily: QuranService.fontFamily(riwaya),
              ),
            ));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            if (goldens && scale == 1.0 && surah != 2) {
              await expectLater(
                find.byType(MushafView),
                matchesGoldenFile(
                    'goldens/${riwaya.name}_${surah}_${entry.key}.png'),
              );
            }
          });
        }
      }
    }
  }
}

Widget _app({required double scale, required Widget child}) {
  return MaterialApp(
    theme: AppTheme.dark,
    debugShowCheckedModeBanner: false,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Scaffold(body: child),
      ),
    ),
  );
}
