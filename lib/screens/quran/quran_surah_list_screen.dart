import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/data/surah_names_fr.dart';
import '../../core/services/local_store.dart';
import '../../core/services/quran_audio_downloads.dart';
import '../../core/services/quran_service.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../models/quran_surah.dart';
import '../../providers/quran_provider.dart';
import 'quran_sources_sheet.dart';

class QuranSurahListScreen extends ConsumerStatefulWidget {
  const QuranSurahListScreen({super.key});

  @override
  ConsumerState<QuranSurahListScreen> createState() =>
      _QuranSurahListScreenState();
}

class _QuranSurahListScreenState extends ConsumerState<QuranSurahListScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final surahsAsync = ref.watch(quranSurahListProvider);
    final bookmarks = ref.watch(quranBookmarksProvider);
    final riwaya = ref.watch(quranRiwayaProvider);
    ref.watch(quranAudioDownloadsRevisionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Coran'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Sources du Coran',
            onPressed: () => showQuranSources(context),
          ),
          _RiwayaButton(
            riwaya: ref.watch(quranRiwayaProvider),
            onSelected: (riwaya) {
              ref.read(quranRiwayaProvider.notifier).state = riwaya;
              LocalStore.setQuranRiwaya(riwaya);
            },
          ),
          IconButton(
            // White artwork: needs a dark disc on the light theme.
            icon: Container(
              width: 38,
              height: 38,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).brightness == Brightness.light
                    ? AppTheme.primary
                    : Colors.transparent,
              ),
              child: Image.asset(AppConstants.xassidaSmallIconAsset),
            ),
            tooltip: 'Xassida',
            onPressed: () => context.push('/xassida'),
          ),
        ],
      ),
      body: surahsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              friendlyErrorMessage(err),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (surahs) {
          final query = _query.toLowerCase();
          final filtered = query.isEmpty
              ? surahs
              : surahs
                  .where((s) =>
                      '${s.number}' == query ||
                      surahNameFr(s.number).toLowerCase().contains(query) ||
                      s.name.contains(_query))
                  .toList();
          final lastBookmark = _latestBookmark(bookmarks);
          final totalAyahs =
              surahs.fold<int>(0, (sum, s) => sum + s.numberOfAyahs);

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: filtered.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _QuranHeader(
                        surahCount: surahs.length, ayahCount: totalAyahs),
                    if (lastBookmark != null) ...[
                      const SizedBox(height: 12),
                      _ResumeCard(
                        surah: lastBookmark.$1,
                        ayah: lastBookmark.$2,
                        riwaya: lastBookmark.$3,
                        onTap: () {
                          // Its verse number only means something in the
                          // riwaya it was set in.
                          ref.read(quranRiwayaProvider.notifier).state =
                              lastBookmark.$3;
                          LocalStore.setQuranRiwaya(lastBookmark.$3);
                          context.push(
                              '/quran/${lastBookmark.$1}?ayah=${lastBookmark.$2}');
                        },
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      onChanged: (v) => setState(() => _query = v.trim()),
                      decoration: InputDecoration(
                        hintText: 'Rechercher une sourate (nom ou numéro)…',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Aucune sourate pour « $_query ».',
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                );
              }
              final surah = filtered[index - 1];
              return _SurahTile(
                surah: surah,
                downloaded:
                    QuranAudioDownloads.isDownloaded(riwaya, surah.number),
                onTap: () => context.push('/quran/${surah.number}'),
              );
            },
          );
        },
      ),
    );
  }

  /// The most recently added bookmark as (surah, ayah, riwaya), if any.
  (int, int, QuranRiwaya)? _latestBookmark(List<Map> bookmarks) {
    if (bookmarks.isEmpty) return null;
    final sorted = [...bookmarks]..sort((a, b) =>
        (b['addedAt'] as String? ?? '')
            .compareTo(a['addedAt'] as String? ?? ''));
    final latest = sorted.first;
    final surah = latest['surah'] as int?;
    final ayah = latest['ayah'] as int?;
    final riwaya =
        latest['riwaya'] == 'warsh' ? QuranRiwaya.warsh : QuranRiwaya.hafs;
    return surah == null || ayah == null ? null : (surah, ayah, riwaya);
  }
}

/// Hafs / Warsh switch: the Arabic text and the recitation follow it.
class _RiwayaButton extends StatelessWidget {
  final QuranRiwaya riwaya;
  final ValueChanged<QuranRiwaya> onSelected;
  const _RiwayaButton({required this.riwaya, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return PopupMenuButton<QuranRiwaya>(
      tooltip: 'Riwaya',
      initialValue: riwaya,
      position: PopupMenuPosition.under,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final r in QuranRiwaya.values)
          PopupMenuItem(
            value: r,
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: r == riwaya
                      ? Icon(Icons.check, size: 18, color: accent)
                      : null,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r == QuranRiwaya.hafs
                          ? "Hafs 'an 'Asim"
                          : "Warsh 'an Nafi'"),
                      Text(
                        r == QuranRiwaya.hafs
                            ? 'Récitation : Mahmoud Khalil Al-Husary'
                            : 'Récitation : Laayoun El Kouchi',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(riwaya.label,
                style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
            Icon(Icons.arrow_drop_down, size: 18, color: accent),
          ],
        ),
      ),
    );
  }
}

class _QuranHeader extends StatelessWidget {
  final int surahCount;
  final int ayahCount;

  const _QuranHeader({required this.surahCount, required this.ayahCount});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, Color(0xFF0D2A1F)],
        ),
      ),
      child: Column(
        children: [
          const Text(
            'القرآن الكريم',
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$surahCount sourates · ${_thousands(ayahCount)} versets',
            style: TextStyle(
                color: accent, fontWeight: FontWeight.w600, letterSpacing: 0.3),
          ),
        ],
      ),
    );
  }

  /// French thousands separator: 6236 → "6 236".
  static String _thousands(int value) => value
      .toString()
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]} ');
}

class _ResumeCard extends StatelessWidget {
  final int surah;
  final int ayah;
  final QuranRiwaya riwaya;
  final VoidCallback onTap;

  const _ResumeCard({
    required this.surah,
    required this.ayah,
    required this.riwaya,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.bookmark, color: accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reprendre la lecture',
                        style: TextStyle(
                            fontSize: 12,
                            color: accent,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      '${surahNameFr(surah)} · verset $ayah'
                      '${riwaya == QuranRiwaya.warsh ? ' (Warsh)' : ''}',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  final QuranSurah surah;
  final VoidCallback onTap;

  /// Its recitation is on the device (current riwaya): plays offline.
  final bool downloaded;

  const _SurahTile(
      {required this.surah, required this.onTap, this.downloaded = false});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                _StarNumber(number: surah.number, color: accent),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        surahNameFr(surah.number),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            '${surah.numberOfAyahs} versets',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          if (downloaded) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.download_done, size: 15, color: accent),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                'Hors ligne',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: accent),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  surah.name,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                      fontSize: 18, color: accent, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Surah number inside an eight-pointed star, drawn as two squares, one
/// rotated by 45°.
class _StarNumber extends StatelessWidget {
  final int number;
  final Color color;

  const _StarNumber({required this.number, required this.color});

  @override
  Widget build(BuildContext context) {
    Widget square(double angle) => Transform.rotate(
          angle: angle,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              border: Border.all(color: color, width: 1.4),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        );
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          square(0),
          square(math.pi / 4),
          // Fixed-size star: ignore the system text scale and shrink the
          // number if needed.
          SizedBox(
            width: 26,
            height: 20,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
