import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../models/quran_ayah.dart';
import '../../models/quran_surah.dart';

/// Reading tradition of the Arabic text and its recitation.
enum QuranRiwaya {
  hafs('Hafs'),
  warsh('Warsh');

  const QuranRiwaya(this.label);
  final String label;
}

/// Quran text and recitation.
///
/// The Arabic text (Uthmani) and the French translation (Hamidullah) are
/// bundled in assets/quran/quran.json, generated from the AlQuran Cloud API,
/// so every surah reads offline. Only recitation audio is streamed; its URL
/// is derived from the verse's global number.
class QuranService {
  QuranService._();

  static const String _asset = 'assets/quran/quran.json';
  static const String _audioBase =
      'https://cdn.islamic.network/quran/audio/128/ar.husary'; // Mahmoud Khalil Al-Husary

  /// Warsh 'an Nafi' text from the King Fahd Complex (KFGQPC Warsh Uthmanic
  /// data v10), with its own numbering (6214 verses) and Mushaf pages, for
  /// the KFGQPCWarsh font. Each verse lists the Hafs verses it covers, used
  /// to show the French translation. End-of-verse numbers are drawn by the
  /// app.
  static const String _warshAsset = 'assets/quran/quran_warsh.json';

  /// Laayoun El Kouchi, Warsh (mp3quran.net): one file per surah (SSS.mp3).
  /// Verse timings come from mp3quran's ayat_timing API (read 16) and match
  /// the KFGQPC numbering.
  static const String _warshAudioBase =
      'https://cdn.mp3quran.net/audio/laayoun-kouchi/r1';
  static const String _warshTimingsAsset =
      'assets/quran/warsh_timings_kouchi.json';

  /// Per surah, per verse: [startMs, endMs].
  static Future<List<List<List<int>>>>? _warshTimings;

  static Future<List<List<List<int>>>> _loadWarshTimings() =>
      _warshTimings ??= () async {
        final raw =
            jsonDecode(await rootBundle.loadString(_warshTimingsAsset)) as List;
        return [
          for (final surah in raw)
            [
              for (final verse in surah as List)
                [for (final ms in verse as List) ms as int],
            ],
        ];
      }();

  static Future<List<_WarshSurah>>? _warsh;

  static Future<List<_WarshSurah>> _loadWarsh() => _warsh ??= () async {
        final raw = await rootBundle.loadString(_warshAsset);
        return compute(_parseWarsh, raw);
      }();

  /// The Basmala as each riwaya writes it (its own line in the Mushaf view).
  static String basmala(QuranRiwaya riwaya) => riwaya == QuranRiwaya.warsh
      ? 'بِسْمِ اِ۬للَّهِ اِ۬لرَّحْمَٰنِ اِ۬لرَّحِيمِ'
      : 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

  /// Font drawing each riwaya's text: the Warsh text uses marks only its
  /// own KFGQPC font places correctly.
  static String fontFamily(QuranRiwaya riwaya) =>
      riwaya == QuranRiwaya.warsh ? 'KFGQPCWarsh' : 'AmiriQuran';

  /// The surah's name for the Mushaf banner, written for [fontFamily].
  static Future<String> mushafSurahName(
      int surahNumber, QuranRiwaya riwaya) async {
    if (riwaya == QuranRiwaya.warsh) {
      return 'سُورَةُ ${(await _loadWarsh())[surahNumber - 1].name}';
    }
    return (await _load())[surahNumber - 1].name;
  }

  /// Parsed on first use, then kept in memory.
  static Future<List<_SurahData>>? _data;

  static Future<void> init() async {
    // Deletes the obsolete network cache in the background. Skipped on the
    // web, where the deletion can block while another tab is open.
    if (kIsWeb) return;
    unawaited(() async {
      for (final box in ['quran_surah_list', 'quran_ayahs_cache']) {
        try {
          await Hive.deleteBoxFromDisk(box);
        } catch (_) {}
      }
    }());
  }

  static Future<List<_SurahData>> _load() => _data ??= () async {
        final raw = await rootBundle.loadString(_asset);
        return compute(_parse, raw);
      }();

  static Future<List<QuranSurah>> fetchSurahList(
      {QuranRiwaya riwaya = QuranRiwaya.hafs}) async {
    final data = await _load();
    final warsh = riwaya == QuranRiwaya.warsh ? await _loadWarsh() : null;
    return [
      for (final s in data)
        QuranSurah(
          number: s.number,
          name: s.name,
          englishName: s.englishName,
          englishNameTranslation: s.englishNameTranslation,
          numberOfAyahs: warsh != null
              ? warsh[s.number - 1].verses.length
              : s.ayahs.length,
        ),
    ];
  }

  static Future<List<QuranAyah>> fetchSurahAyahs(
    int surahNumber, {
    QuranRiwaya riwaya = QuranRiwaya.hafs,
  }) async {
    final data = await _load();
    final surah = data[surahNumber - 1];
    String pad(int n) => n.toString().padLeft(3, '0');
    if (riwaya == QuranRiwaya.warsh) {
      final warsh = (await _loadWarsh())[surahNumber - 1];
      final timings = (await _loadWarshTimings())[surahNumber - 1];
      return [
        for (var i = 0; i < warsh.verses.length; i++)
          QuranAyah(
            numberInSurah: i + 1,
            arabicText: warsh.verses[i].text,
            frenchText: [
              for (final h in warsh.verses[i].hafsVerses) surah.ayahs[h - 1].$2,
            ].join(' '),
            audioUrl: '$_warshAudioBase/${pad(surahNumber)}.mp3',
            page: warsh.verses[i].page,
            audioStartMs: timings[i][0],
            audioEndMs: timings[i][1],
          ),
      ];
    }
    return [
      for (var i = 0; i < surah.ayahs.length; i++)
        QuranAyah(
          numberInSurah: i + 1,
          arabicText: surah.ayahs[i].$1,
          frenchText: surah.ayahs[i].$2,
          audioUrl: '$_audioBase/${surah.firstGlobalNumber + i}.mp3',
        ),
    ];
  }
}

class _SurahData {
  final int number;
  final String name;
  final String englishName;
  final String englishNameTranslation;

  /// Global number (1–6236) of the surah's first verse, used in audio URLs.
  final int firstGlobalNumber;

  /// (Arabic, French) per verse.
  final List<(String, String)> ayahs;

  const _SurahData(this.number, this.name, this.englishName,
      this.englishNameTranslation, this.firstGlobalNumber, this.ayahs);
}

class _WarshVerse {
  final String text;
  final int page;
  final List<int> hafsVerses;
  const _WarshVerse(this.text, this.page, this.hafsVerses);
}

class _WarshSurah {
  final String name;
  final List<_WarshVerse> verses;
  const _WarshSurah(this.name, this.verses);
}

/// [{"name": ..., "v": [[text, page, [hafs verse numbers]], ...]}, ...]
List<_WarshSurah> _parseWarsh(String raw) => [
      for (final s in jsonDecode(raw) as List)
        _WarshSurah(
          (s as Map<String, dynamic>)['name'] as String,
          [
            for (final v in s['v'] as List)
              _WarshVerse(
                (v as List)[0] as String,
                v[1] as int,
                [for (final h in v[2] as List) h as int],
              ),
          ],
        ),
    ];

List<_SurahData> _parse(String raw) {
  final surahs = jsonDecode(raw) as List;
  var global = 1;
  final result = <_SurahData>[];
  for (final s in surahs) {
    final map = s as Map<String, dynamic>;
    final ayahs = [
      for (final a in map['a'] as List)
        ((a as List)[0] as String, a[1] as String),
    ];
    result.add(_SurahData(
      map['n'] as int,
      map['name'] as String,
      map['en'] as String,
      map['enT'] as String,
      global,
      ayahs,
    ));
    global += ayahs.length;
  }
  return result;
}
