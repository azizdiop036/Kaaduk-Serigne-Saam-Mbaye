import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/data/mushaf_pages.dart';
import '../../core/theme.dart';
import '../../core/utils/insets.dart';
import '../../models/quran_ayah.dart';

/// Ornaments and page numbers (the verse text uses [MushafView.fontFamily]).
const _fontFamily = 'AmiriQuran';

/// Madinah Mushaf page (1–604) that holds this verse.
int mushafPageOf(int surah, int ayah) {
  var low = 0;
  var high = mushafPageStarts.length - 1;
  while (low < high) {
    final mid = (low + high + 1) ~/ 2;
    final (s, a) = mushafPageStarts[mid];
    if (s < surah || (s == surah && a <= ayah)) {
      low = mid;
    } else {
      high = mid - 1;
    }
  }
  return low + 1;
}

/// 12 → "١٢" (Arabic-Indic digits, as printed in a Mushaf).
String arabicDigits(int n) => n
    .toString()
    .split('')
    .map((d) => String.fromCharCode(0x0660 + int.parse(d)))
    .join();

class _Page {
  final int number;
  final List<QuranAyah> ayahs;
  const _Page(this.number, this.ayahs);
}

/// The surah laid out like a printed Mushaf: continuous Arabic text in the
/// Amiri Quran font, split where the Madinah Mushaf turns its pages, each
/// page framed, the surah opening on a decorated banner and the Basmala,
/// every verse closed by its numbered rosette (۝).
class MushafView extends StatefulWidget {
  final int surahNumber;
  final String surahName;
  final List<QuranAyah> ayahs;

  /// Verse shaded on the page: the one being recited, or the bookmark the
  /// reader came back to.
  final int? highlightedAyah;

  /// Verse to open on.
  final int? initialAyah;
  final bool Function(int ayah) isBookmarked;
  final ValueChanged<QuranAyah> onAyahTap;

  /// Shown after the last page ("Sourate suivante").
  final Widget footer;

  /// Written as the chosen riwaya spells it; null where none is printed
  /// on its own line (At-Tawba; Al-Fatiha in Hafs, where it's verse 1).
  final String? basmala;

  /// Font of the riwaya's text (Amiri Quran for Hafs, KFGQPC for Warsh).
  final String fontFamily;

  const MushafView({
    super.key,
    required this.surahNumber,
    required this.surahName,
    required this.ayahs,
    required this.highlightedAyah,
    required this.initialAyah,
    required this.isBookmarked,
    required this.onAyahTap,
    required this.footer,
    required this.basmala,
    required this.fontFamily,
  });

  @override
  State<MushafView> createState() => MushafViewState();
}

class MushafViewState extends State<MushafView> {
  final _itemScrollController = ItemScrollController();
  final _scrollOffsetController = ScrollOffsetController();
  final _viewportKey = GlobalKey();
  final Map<int, GlobalKey> _textKeys = {};

  /// Per page index: verse number → its first character in the page text.
  final Map<int, Map<int, int>> _verseStarts = {};
  late List<_Page> _pages;

  @override
  void initState() {
    super.initState();
    _pages = _paginate();
    final initial = widget.initialAyah;
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _alignVerse(_pageIndexOf(initial), initial, animate: false);
        }
      });
    }
  }

  @override
  void didUpdateWidget(MushafView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ayahs != widget.ayahs ||
        oldWidget.surahNumber != widget.surahNumber) {
      _pages = _paginate();
      _verseStarts.clear();
    }
  }

  List<_Page> _paginate() {
    final pages = <_Page>[];
    for (final ayah in widget.ayahs) {
      // Warsh verses carry their own Mushaf's page; Hafs uses Madinah's.
      final number =
          ayah.page ?? mushafPageOf(widget.surahNumber, ayah.numberInSurah);
      if (pages.isEmpty || pages.last.number != number) {
        pages.add(_Page(number, [ayah]));
      } else {
        pages.last.ayahs.add(ayah);
      }
    }
    return pages;
  }

  int _pageIndexOf(int ayah) =>
      _pages.indexWhere((p) => p.ayahs.any((a) => a.numberInSurah == ayah));

  /// Brings [ayah] near the top of the screen ("Lire toute la sourate").
  Future<void> scrollToAyah(int ayah) async {
    final index = _pageIndexOf(ayah);
    if (index < 0) return;
    if (_textKeys[index]?.currentContext == null) {
      if (!_itemScrollController.isAttached) return;
      await _itemScrollController.scrollTo(
        index: index,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
    await _alignVerse(index, ayah, animate: true);
  }

  /// A page can be taller than the screen: scroll on to the verse's line.
  Future<void> _alignVerse(int index, int ayah, {required bool animate}) async {
    final paragraph = _textKeys[index]?.currentContext?.findRenderObject();
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final start = _verseStarts[index]?[ayah];
    if (paragraph is! RenderParagraph ||
        viewport is! RenderBox ||
        start == null) {
      return;
    }
    final caret =
        paragraph.getOffsetForCaret(TextPosition(offset: start), Rect.zero);
    final y = paragraph.localToGlobal(caret).dy -
        viewport.localToGlobal(Offset.zero).dy;
    final delta = y - 72;
    if (delta.abs() < 8) return;
    await _scrollOffsetController.animateScroll(
      offset: delta,
      duration: Duration(milliseconds: animate ? 350 : 1),
      curve: Curves.easeInOut,
    );
  }

  void _onTapText(int index, TapUpDetails details) {
    final paragraph = _textKeys[index]?.currentContext?.findRenderObject();
    final starts = _verseStarts[index];
    if (paragraph is! RenderParagraph || starts == null) return;
    final offset = paragraph
        .getPositionForOffset(paragraph.globalToLocal(details.globalPosition))
        .offset;
    int? tapped;
    for (final entry in starts.entries) {
      if (entry.value <= offset) tapped = entry.key;
    }
    if (tapped == null) return;
    final ayah =
        _pages[index].ayahs.firstWhere((a) => a.numberInSurah == tapped);
    widget.onAyahTap(ayah);
  }

  String _verseText(QuranAyah ayah) {
    final text = ayah.arabicText.replaceAll('﻿', '').trim();
    // The source puts the Basmala at the head of every surah's first verse;
    // the Mushaf prints it on its own line instead (not a verse, except in
    // Al-Fatiha; At-Tawba has none).
    if (ayah.numberInSurah == 1 &&
        widget.surahNumber != 1 &&
        widget.surahNumber != 9) {
      final words = text.split(' ');
      if (words.length > 4 && words.first.endsWith('سْمِ')) {
        return words.skip(4).join(' ');
      }
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initialAyah;
    final initialIndex = initial == null ? -1 : _pageIndexOf(initial);
    return KeyedSubtree(
      key: _viewportKey,
      child: ScrollablePositionedList.builder(
        itemScrollController: _itemScrollController,
        scrollOffsetController: _scrollOffsetController,
        initialScrollIndex: initialIndex < 0 ? 0 : initialIndex,
        padding:
            withBottomInset(context, const EdgeInsets.fromLTRB(10, 4, 10, 12)),
        itemCount: _pages.length + 1,
        itemBuilder: (context, index) =>
            index == _pages.length ? widget.footer : _buildPage(context, index),
      ),
    );
  }

  Widget _buildPage(BuildContext context, int index) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppTheme.accentOf(context);
    final paper = dark ? const Color(0xFF13251C) : const Color(0xFFFFFAEE);
    final ink = dark ? const Color(0xFFF2ECDD) : const Color(0xFF1F1A12);
    final page = _pages[index];
    // Scales with the screen width, from 21 on phones to 34 on tablets.
    final textSize = (MediaQuery.sizeOf(context).width / 17).clamp(21.0, 34.0);

    final spans = <TextSpan>[];
    final starts = <int, int>{};
    var position = 0;
    for (final ayah in page.ayahs) {
      starts[ayah.numberInSurah] = position;
      final text = '${_verseText(ayah)} ';
      // Amiri Quran draws the rosette from U+06DD + digits; the KFGQPC
      // font turns the digits themselves into its verse ornament (as in
      // its own text, number set right after the verse).
      final marker = widget.fontFamily == _fontFamily
          ? '۝${arabicDigits(ayah.numberInSurah)} '
          : ' ${arabicDigits(ayah.numberInSurah)} ';
      final highlighted = ayah.numberInSurah == widget.highlightedAyah;
      final background =
          highlighted ? accent.withValues(alpha: dark ? 0.22 : 0.28) : null;
      spans
        ..add(
            TextSpan(text: text, style: TextStyle(backgroundColor: background)))
        ..add(TextSpan(
          text: marker,
          style: TextStyle(
            backgroundColor: background,
            // A bookmarked verse's rosette takes the accent color.
            color: widget.isBookmarked(ayah.numberInSurah) ? accent : ink,
          ),
        ));
      position += text.length + marker.length;
    }
    _verseStarts[index] = starts;
    final textKey = _textKeys.putIfAbsent(index, GlobalKey.new);
    final opensSurah = page.ayahs.first.numberInSurah == 1;
    final showBasmala = opensSurah && widget.basmala != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: accent, width: 1.6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.35 : 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                    color: accent.withValues(alpha: 0.55), width: 0.8),
              ),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (opensSurah) ...[
                    _SurahBanner(
                      name: widget.surahName,
                      nameFont: widget.fontFamily,
                      nameSize: textSize + 1,
                      accent: accent,
                      ink: ink,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (showBasmala) ...[
                    Text(
                      widget.basmala!,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontSize: textSize + 2,
                          color: ink,
                          height: 1.8),
                    ),
                    const SizedBox(height: 8),
                  ],
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) => _onTapText(index, details),
                    child: RichText(
                      key: textKey,
                      textAlign: TextAlign.justify,
                      textDirection: TextDirection.rtl,
                      textScaler: MediaQuery.textScalerOf(context),
                      text: TextSpan(
                        style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontSize: textSize,
                            height: 2.05,
                            color: ink),
                        children: spans,
                      ),
                    ),
                  ),
                  ...[
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border:
                              Border.all(color: accent.withValues(alpha: 0.7)),
                        ),
                        child: Text(
                          arabicDigits(page.number),
                          style: TextStyle(
                              fontFamily: _fontFamily,
                              fontSize: 15,
                              color: ink),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            for (final alignment in const [
              Alignment.topLeft,
              Alignment.topRight,
              Alignment.bottomLeft,
              Alignment.bottomRight,
            ])
              Positioned.fill(
                child: Align(
                    alignment: alignment,
                    child: _CornerOrnament(color: accent)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Decorated band carrying the surah's name, as at the head of a surah in
/// a printed Mushaf.
class _SurahBanner extends StatelessWidget {
  final String name;
  final String nameFont;
  final double nameSize;
  final Color accent;
  final Color ink;
  const _SurahBanner({
    required this.name,
    required this.nameFont,
    required this.nameSize,
    required this.accent,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final ornament =
        TextStyle(fontFamily: _fontFamily, fontSize: 20, color: accent);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent, width: 1.4),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: accent.withValues(alpha: 0.5), width: 0.8),
          gradient: LinearGradient(
            colors: [
              accent.withValues(alpha: 0.05),
              accent.withValues(alpha: 0.2),
              accent.withValues(alpha: 0.05),
            ],
          ),
        ),
        child: Row(
          children: [
            Text('۞', style: ornament),
            Expanded(
              child: Text(
                name,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontFamily: nameFont,
                    fontSize: nameSize,
                    color: ink,
                    height: 1.7),
              ),
            ),
            Text('۞', style: ornament),
          ],
        ),
      ),
    );
  }
}

/// Small diamond set in each inner corner of the page frame.
class _CornerOrnament extends StatelessWidget {
  final Color color;
  const _CornerOrnament({required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Transform.rotate(
        angle: 0.785398,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(1)),
        ),
      ),
    );
  }
}
