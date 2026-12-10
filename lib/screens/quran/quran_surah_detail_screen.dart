import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/data/surah_names_fr.dart';
import '../../core/services/local_store.dart';
import '../../core/services/quran_audio_downloads.dart';
import '../../core/utils/confirm_dialog.dart';
import '../../core/services/quran_service.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../models/quran_ayah.dart';
import '../../providers/player_provider.dart';
import '../../providers/quran_provider.dart';
import '../../core/utils/insets.dart';
import 'mushaf_view.dart';

/// Number of the last surah.
const int _lastSurahNumber = 114;

/// Verse recitation player, owned by [AudioPlayerService] and kept for the
/// app's lifetime: just_audio_background does not support recreating
/// players. Stop it when leaving the screen, never dispose it, and call
/// `prepareVersePlayback()` before loading a source.
final _versePlayerProvider =
    Provider((ref) => ref.watch(audioPlayerServiceProvider).versePlayer);

class QuranSurahDetailScreen extends ConsumerStatefulWidget {
  final int surahNumber;

  /// Verse to scroll to, e.g. when resuming from a bookmark.
  final int? initialAyah;

  const QuranSurahDetailScreen(
      {super.key, required this.surahNumber, this.initialAyah});

  @override
  ConsumerState<QuranSurahDetailScreen> createState() =>
      _QuranSurahDetailScreenState();
}

class _QuranSurahDetailScreenState
    extends ConsumerState<QuranSurahDetailScreen> {
  int? _playingAyah;
  final _searchController = TextEditingController();
  String _query = '';

  // Set while the whole surah is playing. Verses are queued in a
  // ConcatenatingAudioSource so the next one is buffered in advance.
  List<QuranAyah>? _playAllQueue;
  StreamSubscription<PlayerState>? _completionSub;
  StreamSubscription<int?>? _currentIndexSub;
  StreamSubscription<Duration>? _positionSub;

  /// True for single-file surah recordings (Warsh), where the current verse
  /// is derived from the playback position.
  bool get _timedPlayback => _playAllQueue?.first.audioStartMs != null;

  // Read in initState: `ref` is not usable in dispose().
  late final AudioPlayer _versePlayer;

  // Keeps the verse being recited visible.
  final _itemScrollController = ItemScrollController();
  List<QuranAyah> _shownAyahs = const [];

  // Opens on the Mushaf page; the translated verse list is a temporary view.
  bool _mushaf = true;

  // Page-specific brightness, independent of the app theme.
  Brightness? _pageBrightness = LocalStore.quranPageBrightness();

  void _togglePageBrightness(Brightness current) {
    final next =
        current == Brightness.dark ? Brightness.light : Brightness.dark;
    setState(() => _pageBrightness = next);
    LocalStore.setQuranPageBrightness(next);
  }

  ThemeData _pageTheme(BuildContext context) {
    final brightness = _pageBrightness ?? Theme.of(context).brightness;
    return brightness == Brightness.dark ? AppTheme.dark : AppTheme.light;
  }

  final _mushafKey = GlobalKey<MushafViewState>();

  void _followVerse(int numberInSurah) {
    if (_mushaf) {
      _mushafKey.currentState?.scrollToAyah(numberInSurah);
      return;
    }
    final index =
        _shownAyahs.indexWhere((a) => a.numberInSurah == numberInSurah);
    if (index < 0 || !_itemScrollController.isAttached) return;
    _itemScrollController.scrollTo(
      index: index,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
      alignment: 0.05,
    );
  }

  @override
  void initState() {
    super.initState();
    final player = _versePlayer = ref.read(_versePlayerProvider);
    _completionSub = player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          _playAllQueue != null) {
        if (mounted) {
          setState(() {
            _playAllQueue = null;
            _playingAyah = null;
          });
        }
      }
    });
    _currentIndexSub = player.currentIndexStream.listen((index) {
      final queue = _playAllQueue;
      if (_timedPlayback) return;
      if (queue != null && index != null && index < queue.length && mounted) {
        setState(() => _playingAyah = queue[index].numberInSurah);
        _followVerse(queue[index].numberInSurah);
      }
    });
    _positionSub = player.positionStream.listen((position) {
      final queue = _playAllQueue;
      if (queue == null || !_timedPlayback || !mounted) return;
      final ms = position.inMilliseconds;
      int? current;
      for (final ayah in queue) {
        if (ayah.audioStartMs! <= ms) current = ayah.numberInSurah;
      }
      // Before verse 1 (isti'adha, Basmala) nothing is marked yet.
      if (current != null && current != _playingAyah) {
        setState(() => _playingAyah = current);
        _followVerse(current);
      }
    });
  }

  @override
  void dispose() {
    // Shared player: stop it, do not dispose it.
    _versePlayer.stop();
    _completionSub?.cancel();
    _currentIndexSub?.cancel();
    _positionSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// The downloaded copy when the surah's recitation is on the device.
  Uri _audioUri(String url) => QuranAudioDownloads.uriFor(
      ref.read(quranRiwayaProvider), widget.surahNumber, url);

  Future<void> _playVerse(QuranAyah ayah) async {
    final player = ref.read(_versePlayerProvider);
    await ref.read(audioPlayerServiceProvider).prepareVersePlayback();
    final tag = MediaItem(
      id: 'quran_${widget.surahNumber}_${ayah.numberInSurah}',
      album: 'Coran',
      title: 'Sourate ${widget.surahNumber}, verset ${ayah.numberInSurah}',
    );
    final source = AudioSource.uri(_audioUri(ayah.audioUrl!), tag: tag);
    // A whole-surah recording plays just this verse's stretch.
    await player.setAudioSource(
      ayah.audioStartMs != null
          ? ClippingAudioSource(
              child: source,
              start: Duration(milliseconds: ayah.audioStartMs!),
              end: Duration(milliseconds: ayah.audioEndMs!),
              tag: tag,
            )
          : source,
    );
    await player.play();
    if (mounted) setState(() => _playingAyah = ayah.numberInSurah);
  }

  Future<void> _startPlayAll(List<QuranAyah> ayahs, {int fromAyah = 1}) async {
    final withAudio = ayahs.where((a) => a.audioUrl != null).toList();
    if (withAudio.isEmpty) return;
    final startIndex = withAudio
        .indexWhere((a) => a.numberInSurah >= fromAyah)
        .clamp(0, withAudio.length - 1);
    final player = ref.read(_versePlayerProvider);
    setState(() => _playAllQueue = withAudio);
    try {
      await ref.read(audioPlayerServiceProvider).prepareVersePlayback();
      if (withAudio.first.audioStartMs != null) {
        // Single recording: seek to the verse (to the very start for verse
        // 1); the position listener tracks the current verse.
        await player.setAudioSource(
          AudioSource.uri(
            _audioUri(withAudio.first.audioUrl!),
            tag: MediaItem(
              id: 'quran_${widget.surahNumber}',
              album: 'Coran',
              title: 'Sourate ${widget.surahNumber}',
            ),
          ),
          initialPosition: fromAyah > 1
              ? Duration(milliseconds: withAudio[startIndex].audioStartMs!)
              : Duration.zero,
        );
        await player.play();
        return;
      }
      await player.setAudioSource(
        ConcatenatingAudioSource(
          children: [
            for (final ayah in withAudio)
              AudioSource.uri(
                _audioUri(ayah.audioUrl!),
                tag: MediaItem(
                  id: 'quran_${widget.surahNumber}_${ayah.numberInSurah}',
                  album: 'Coran',
                  title:
                      'Sourate ${widget.surahNumber}, verset ${ayah.numberInSurah}',
                ),
              ),
          ],
        ),
        initialIndex: startIndex,
      );
      await player.play();
      if (mounted) {
        setState(() => _playingAyah = withAudio[startIndex].numberInSurah);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _playAllQueue = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e))),
        );
      }
    }
  }

  /// Opens the translation and actions of a verse tapped in the Mushaf.
  /// [pageContext] carries the page theme, which the sheet must use.
  void _showAyahSheet(
      BuildContext pageContext, QuranAyah ayah, List<QuranAyah> ayahs) {
    final quranController = ref.read(quranControllerProvider);
    showModalBottomSheet<void>(
      context: pageContext,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final accent = AppTheme.accentOf(sheetContext);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Verset ${ayah.numberInSurah}',
                    style: Theme.of(sheetContext)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: accent),
                  ),
                  const SizedBox(height: 8),
                  if (ayah.frenchText != null)
                    Flexible(
                      child: SingleChildScrollView(
                        child: Text(
                          ayah.frenchText!,
                          style: Theme.of(sheetContext)
                              .textTheme
                              .bodyLarge
                              ?.copyWith(height: 1.5),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (ayah.audioUrl != null)
                        FilledButton.icon(
                          icon: const Icon(Icons.play_arrow),
                          label: const Text("Lire à partir d'ici"),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _startPlayAll(ayahs, fromAyah: ayah.numberInSurah);
                          },
                        ),
                      OutlinedButton.icon(
                        icon: Icon(
                          quranController.isBookmarked(
                                  widget.surahNumber, ayah.numberInSurah)
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                        ),
                        label: Text(
                          quranController.isBookmarked(
                                  widget.surahNumber, ayah.numberInSurah)
                              ? 'Retirer le signet'
                              : 'Ajouter un signet',
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          quranController.toggleBookmark(
                              widget.surahNumber, ayah.numberInSurah);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _stopPlayAll() async {
    await ref.read(_versePlayerProvider).pause();
    if (mounted) {
      setState(() {
        _playAllQueue = null;
        _playingAyah = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ayahsAsync = ref.watch(quranSurahAyahsProvider(widget.surahNumber));
    final quranController = ref.read(quranControllerProvider);
    ref.watch(quranBookmarksRevisionProvider);
    final player = ref.read(_versePlayerProvider);
    final riwaya = ref.watch(quranRiwayaProvider);
    final surahName = ref
            .watch(quranMushafSurahNameProvider(widget.surahNumber))
            .valueOrNull ??
        '';

    final pageTheme = _pageTheme(context);
    // Builder: everything below reads the page's theme, not the app's.
    return Theme(
      data: pageTheme,
      child: Builder(
          builder: (context) => Scaffold(
                appBar: AppBar(
                  title: Text(
                      '${widget.surahNumber}. ${surahNameFr(widget.surahNumber)}'),
                  actions: [
                    if (QuranAudioDownloads.supported)
                      _DownloadButton(
                        riwaya: riwaya,
                        surahNumber: widget.surahNumber,
                        ayahs: ayahsAsync.valueOrNull,
                      ),
                    IconButton(
                      tooltip: pageTheme.brightness == Brightness.dark
                          ? 'Page en mode clair'
                          : 'Page en mode sombre',
                      icon: Icon(
                        pageTheme.brightness == Brightness.dark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                      onPressed: () =>
                          _togglePageBrightness(pageTheme.brightness),
                    ),
                    IconButton(
                      tooltip:
                          _mushaf ? 'Voir la traduction' : 'Voir le Mushaf',
                      icon: Icon(
                          _mushaf ? Icons.translate : Icons.menu_book_outlined),
                      onPressed: () {
                        setState(() {
                          _mushaf = !_mushaf;
                          _query = '';
                          _searchController.clear();
                        });
                      },
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    if (!_mushaf)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v.trim()),
                          decoration: const InputDecoration(
                            hintText: 'Rechercher un verset (texte français)…',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: ayahsAsync.maybeWhen(
                        data: (ayahs) => SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: Icon(_playAllQueue != null
                                ? Icons.stop
                                : Icons.play_circle_outline),
                            label: Text(
                              _playAllQueue != null
                                  ? 'Arrêter la lecture'
                                  : 'Lire toute la sourate',
                            ),
                            onPressed: () => _playAllQueue != null
                                ? _stopPlayAll()
                                : _startPlayAll(ayahs),
                          ),
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ),
                    Expanded(
                      child: ayahsAsync.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, _) =>
                            Center(child: Text(friendlyErrorMessage(err))),
                        data: (ayahs) {
                          if (_mushaf) {
                            return MushafView(
                              key: _mushafKey,
                              surahNumber: widget.surahNumber,
                              surahName: surahName,
                              ayahs: ayahs,
                              highlightedAyah:
                                  _playingAyah ?? widget.initialAyah,
                              initialAyah: widget.initialAyah,
                              isBookmarked: (n) => quranController.isBookmarked(
                                  widget.surahNumber, n),
                              onAyahTap: (ayah) =>
                                  _showAyahSheet(context, ayah, ayahs),
                              footer: _NextSurahPrompt(
                                  currentSurah: widget.surahNumber),
                              // Warsh prints the Basmala above Al-Fatiha too (not a
                              // verse there); Hafs counts it as Al-Fatiha's verse 1.
                              basmala: widget.surahNumber == 9 ||
                                      (widget.surahNumber == 1 &&
                                          riwaya == QuranRiwaya.hafs)
                                  ? null
                                  : QuranService.basmala(riwaya),
                              fontFamily: QuranService.fontFamily(riwaya),
                            );
                          }
                          final filtered = _query.isEmpty
                              ? ayahs
                              : ayahs
                                  .where((a) => (a.frenchText ?? '')
                                      .toLowerCase()
                                      .contains(_query.toLowerCase()))
                                  .toList();
                          final showNextSurahPrompt = _query.isEmpty;
                          // Verses have different heights, so a ListView could not
                          // jump to an arbitrary one.
                          final target = widget.initialAyah == null
                              ? -1
                              : filtered.indexWhere(
                                  (a) => a.numberInSurah == widget.initialAyah);
                          _shownAyahs = filtered;
                          return ScrollablePositionedList.builder(
                            itemScrollController: _itemScrollController,
                            initialScrollIndex: target < 0 ? 0 : target,
                            padding: withBottomInset(
                                context, const EdgeInsets.all(12)),
                            itemCount:
                                filtered.length + (showNextSurahPrompt ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == filtered.length) {
                                return _NextSurahPrompt(
                                    currentSurah: widget.surahNumber);
                              }
                              final ayah = filtered[index];
                              final isBookmarked = quranController.isBookmarked(
                                  widget.surahNumber, ayah.numberInSurah);
                              final isPlaying =
                                  _playingAyah == ayah.numberInSurah;
                              // Highlights the verse being recited, or else the
                              // bookmarked one.
                              final isFramed = _playingAyah != null
                                  ? isPlaying
                                  : ayah.numberInSurah == widget.initialAyah;
                              return Card(
                                shape: isFramed
                                    ? RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                        side: BorderSide(
                                            color: AppTheme.accentOf(context),
                                            width: 1.5),
                                      )
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                              radius: 12,
                                              child: Text(
                                                  '${ayah.numberInSurah}')),
                                          const Spacer(),
                                          if (ayah.audioUrl != null)
                                            IconButton(
                                              icon: Icon(isPlaying
                                                  ? Icons.pause
                                                  : Icons.play_arrow),
                                              onPressed: () async {
                                                // A manual tap always takes over from
                                                // "lire toute la sourate" mode.
                                                setState(
                                                    () => _playAllQueue = null);
                                                if (isPlaying) {
                                                  await player.pause();
                                                  setState(() =>
                                                      _playingAyah = null);
                                                } else {
                                                  try {
                                                    await _playVerse(ayah);
                                                  } catch (e) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                        SnackBar(
                                                            content: Text(
                                                                friendlyErrorMessage(
                                                                    e))),
                                                      );
                                                    }
                                                  }
                                                }
                                              },
                                            ),
                                          IconButton(
                                            icon: Icon(isBookmarked
                                                ? Icons.bookmark
                                                : Icons.bookmark_border),
                                            onPressed: () =>
                                                quranController.toggleBookmark(
                                              widget.surahNumber,
                                              ayah.numberInSurah,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        ayah.arabicText,
                                        textAlign: TextAlign.right,
                                        textDirection: TextDirection.rtl,
                                        // Amiri Quran: also draws the Warsh-specific marks.
                                        style: TextStyle(
                                          fontFamily:
                                              QuranService.fontFamily(riwaya),
                                          fontSize: 22,
                                          height: 1.9,
                                        ),
                                      ),
                                      if (ayah.frenchText != null) ...[
                                        // Leaves room for marks drawn below the line.
                                        const SizedBox(height: 16),
                                        Text(ayah.frenchText!),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              )),
    );
  }
}

/// Downloads the surah's recitation for offline listening; while running
/// it shows the progress (tap to cancel), once done a bin deletes it.
class _DownloadButton extends ConsumerWidget {
  final QuranRiwaya riwaya;
  final int surahNumber;
  final List<QuranAyah>? ayahs;

  const _DownloadButton(
      {required this.riwaya, required this.surahNumber, required this.ayahs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(quranAudioDownloadsRevisionProvider);
    final progress = ref.watch(
        quranAudioDownloadProgressProvider(quranAudioKey(riwaya, surahNumber)));
    final controller = ref.read(quranAudioDownloadControllerProvider);
    final accent = AppTheme.accentOf(context);

    if (progress != null) {
      return IconButton(
        tooltip: 'Annuler le téléchargement',
        onPressed: () => controller.cancel(riwaya, surahNumber),
        icon: SizedBox(
          width: 26,
          height: 26,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: progress > 0 ? progress : null,
                strokeWidth: 2.5,
                color: accent,
              ),
              const Icon(Icons.close, size: 14),
            ],
          ),
        ),
      );
    }

    if (QuranAudioDownloads.isDownloaded(riwaya, surahNumber)) {
      return IconButton(
        // Same as a downloaded teaching in the player: a bin to remove it.
        tooltip: 'Supprimer la récitation téléchargée',
        icon: const Icon(Icons.delete_outline),
        onPressed: () async {
          final mb = QuranAudioDownloads.downloadedBytes(riwaya, surahNumber) /
              (1024 * 1024);
          final confirmed = await confirmAction(
            context,
            title: 'Supprimer la récitation ?',
            message: 'La récitation de la sourate ${surahNameFr(surahNumber)} '
                '(${riwaya.label}, ${mb.toStringAsFixed(1)} Mo) sera supprimée de '
                'votre appareil. Elle restera disponible avec une connexion.',
          );
          if (confirmed) await controller.delete(riwaya, surahNumber);
        },
      );
    }

    final list = ayahs;
    return IconButton(
      tooltip: 'Télécharger la récitation',
      icon: const Icon(Icons.download_outlined),
      onPressed: list == null
          ? null
          : () async {
              final messenger = ScaffoldMessenger.of(context);
              messenger.showSnackBar(const SnackBar(
                content: Text('Téléchargement de la récitation… '
                    "Vous pourrez ensuite l'écouter sans connexion."),
              ));
              try {
                await controller.download(riwaya, surahNumber, list);
                if (QuranAudioDownloads.isDownloaded(riwaya, surahNumber)) {
                  messenger.showSnackBar(SnackBar(
                    content: Text(
                        'Sourate ${surahNameFr(surahNumber)} téléchargée : '
                        "elle s'écoute maintenant sans connexion."),
                  ));
                }
              } catch (e) {
                messenger.showSnackBar(SnackBar(
                  content: Text(
                      'Téléchargement interrompu : ${friendlyErrorMessage(e)} '
                      "Réessayez : il reprendra où il s'est arrêté."),
                ));
              }
            },
    );
  }
}

class _NextSurahPrompt extends StatelessWidget {
  final int currentSurah;
  const _NextSurahPrompt({required this.currentSurah});

  @override
  Widget build(BuildContext context) {
    final isLastSurah = currentSurah >= _lastSurahNumber;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(
            'Fin de la sourate',
            style: TextStyle(
                color: AppTheme.accentOf(context), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          if (isLastSurah)
            const Text(
              'Vous avez atteint la dernière sourate du Coran.',
              textAlign: TextAlign.center,
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.arrow_forward),
              label: Text(
                'Sourate suivante : ${surahNameFr(currentSurah + 1)}',
              ),
              onPressed: () =>
                  context.pushReplacement('/quran/${currentSurah + 1}'),
            ),
        ],
      ),
    );
  }
}
