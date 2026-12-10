import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/biography_series.dart';
import '../../providers/biography_provider.dart';
import '../../providers/library_provider.dart';
import '../../core/utils/insets.dart';

class BiographyScreen extends ConsumerStatefulWidget {
  const BiographyScreen({super.key});

  @override
  ConsumerState<BiographyScreen> createState() => _BiographyScreenState();
}

class _BiographyScreenState extends ConsumerState<BiographyScreen> {
  // Série picked from the header's "Séries" dropdown; null = none yet.
  int? _selectedSeries;
  final _seriesKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final bioAsync = ref.watch(biographyTextProvider);
    final subtitleAsync = ref.watch(biographySubtitleProvider);
    final teachingsLabelAsync = ref.watch(biographyTeachingsLabelProvider);
    final seriesLabelAsync = ref.watch(biographySeriesLabelProvider);
    final chronologyAsync = ref.watch(biographyChronologyProvider);
    final photoArchivesAsync = ref.watch(biographyPhotoArchivesProvider);
    final audiosAsync = ref.watch(publishedAudiosProvider);
    // Biography chapters, not the audio `series` table.
    final bioSeries = ref.watch(biographySeriesProvider).valueOrNull ??
        const <BiographySeries>[];

    final teachingsLabel =
        (teachingsLabelAsync.valueOrNull?.trim().isNotEmpty ?? false)
            ? teachingsLabelAsync.valueOrNull!.trim()
            : '${audiosAsync.valueOrNull?.length ?? 0}';
    final seriesLabel =
        (seriesLabelAsync.valueOrNull?.trim().isNotEmpty ?? false)
            ? seriesLabelAsync.valueOrNull!.trim()
            : '${bioSeries.length}';
    final subtitle = (subtitleAsync.valueOrNull?.trim().isNotEmpty ?? false)
        ? subtitleAsync.valueOrNull!.trim()
        : 'Enseignant et guide spirituel';
    final bio = bioAsync.valueOrNull?.trim() ?? '';
    final chronologyEntries = (chronologyAsync.valueOrNull ?? '')
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final photoArchives = photoArchivesAsync.valueOrNull?.trim() ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Biographie')),
      body: bioAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: withBottomInset(
                  context, const EdgeInsets.fromLTRB(16, 8, 16, 32)),
              children: [
                _Header(
                  subtitle: subtitle,
                  teachingsLabel: teachingsLabel,
                  seriesLabel: seriesLabel,
                  series: bioSeries,
                  selectedSeries: _selected(bioSeries),
                  onSelectSeries: (i) {
                    setState(() => _selectedSeries = i);
                    // Bring the chosen série's text into view.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final target = _seriesKey.currentContext;
                      if (target != null) {
                        Scrollable.ensureVisible(
                          target,
                          duration: const Duration(milliseconds: 300),
                          alignment: 0.05,
                        );
                      }
                    });
                  },
                ),
                // The general text; hidden when empty if séries carry the
                // biography instead.
                if (bio.isNotEmpty || bioSeries.isEmpty) ...[
                  const SizedBox(height: 16),
                  _Section(
                    icon: Icons.menu_book_outlined,
                    title: 'Biographie',
                    child: Text(
                      bio.isNotEmpty ? bio : 'Biographie à venir.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(height: 1.6),
                    ),
                  ),
                ],
                // The série chosen from the header's "Séries" dropdown.
                if (_selected(bioSeries) case final i?) ...[
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    key: _seriesKey,
                    duration: const Duration(milliseconds: 200),
                    child: _Section(
                      key: ValueKey(i),
                      icon: Icons.auto_stories_outlined,
                      title: _seriesName(bioSeries, i),
                      child: Text(
                        bioSeries[i].text.isNotEmpty
                            ? bioSeries[i].text
                            : 'Texte à venir.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(height: 1.6),
                      ),
                    ),
                  ),
                ],
                if (chronologyEntries.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _Section(
                    icon: Icons.timeline,
                    title: 'Chronologie',
                    child: _Timeline(entries: chronologyEntries),
                  ),
                ],
                if (photoArchives.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _PhotoArchivesCard(count: photoArchives),
                ],
              ],
            ),
    );
  }

  /// The chosen série, or null if none is selected or it no longer exists.
  int? _selected(List<BiographySeries> series) {
    final i = _selectedSeries;
    return i != null && i < series.length ? i : null;
  }
}

/// The série title, or "Série N" when it has none.
String _seriesName(List<BiographySeries> series, int i) {
  final title = series[i].title.trim();
  return title.isNotEmpty ? title : 'Série ${i + 1}';
}

class _Header extends StatelessWidget {
  final String subtitle;
  final String teachingsLabel;
  final String seriesLabel;
  final List<BiographySeries> series;
  final int? selectedSeries;
  final ValueChanged<int> onSelectSeries;

  const _Header({
    required this.subtitle,
    required this.teachingsLabel,
    required this.seriesLabel,
    required this.series,
    required this.selectedSeries,
    required this.onSelectSeries,
  });

  @override
  Widget build(BuildContext context) {
    // Softened, slightly see-through accent on the green header: gold in
    // light mode, mint in dark mode.
    final gold = AppTheme.accentOf(context).withValues(alpha: 0.7);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.primary, Color(0xFF0D2A1F)],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 136,
            height: 136,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  (dark ? const Color(0xFF8FF2CF) : const Color(0xFFE9CD87))
                      .withValues(alpha: 0.7),
                  gold,
                ],
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primary,
              ),
              child: ClipOval(
                  child:
                      Image.asset(AppConstants.logoAsset, fit: BoxFit.cover)),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Seriñ Saam Mbay',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14, color: gold, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                  child:
                      _StatPill(value: teachingsLabel, label: 'Enseignements')),
              const SizedBox(width: 12),
              Expanded(
                child: series.isEmpty
                    ? _StatPill(value: seriesLabel, label: 'Séries')
                    : PopupMenuButton<int>(
                        tooltip: 'Choisir une série',
                        position: PopupMenuPosition.under,
                        onSelected: onSelectSeries,
                        itemBuilder: (context) => [
                          for (var i = 0; i < series.length; i++)
                            PopupMenuItem<int>(
                              value: i,
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    child: i == selectedSeries
                                        ? Icon(Icons.check,
                                            size: 18,
                                            color: AppTheme.accentOf(context))
                                        : null,
                                  ),
                                  Expanded(
                                    child: Text(
                                      _seriesName(series, i),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        child: _StatPill(
                            value: seriesLabel,
                            label: 'Séries',
                            dropdown: true),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String value;
  final String label;
  final bool dropdown;

  const _StatPill(
      {required this.value, required this.label, this.dropdown = false});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context).withValues(alpha: 0.7);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: accent),
              ),
              if (dropdown)
                Icon(Icons.arrow_drop_down, size: 18, color: accent),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _Section(
      {super.key,
      required this.icon,
      required this.title,
      required this.child});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 20, color: accent),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

/// Vertical timeline: a dot per entry joined by a line. An entry starting
/// with a year ("1945 : …", "1945 - …") gets the year in a gold chip.
class _Timeline extends StatelessWidget {
  final List<String> entries;

  const _Timeline({required this.entries});

  static final _yearPrefix = RegExp(r'^(\d{3,4})\s*[:\-–—,.]?\s+(.*)$');

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final lineColor = accent.withValues(alpha: 0.35);
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 20,
                  child: Column(
                    children: [
                      Container(
                          width: 2,
                          height: 6,
                          color: i == 0 ? Colors.transparent : lineColor),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                          border: Border.all(
                              color: accent.withValues(alpha: 0.3), width: 3),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          width: 2,
                          color: i == entries.length - 1
                              ? Colors.transparent
                              : lineColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _entry(context, entries[i], accent),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _entry(BuildContext context, String entry, Color accent) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5);
    final match = _yearPrefix.firstMatch(entry);
    if (match == null) return Text(entry, style: style);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            match.group(1)!,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              // Darker on the cream background for contrast.
              color: isDark ? accent : const Color(0xFF8A6A1F),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(match.group(2)!, style: style),
      ],
    );
  }
}

class _PhotoArchivesCard extends StatelessWidget {
  final String count;

  const _PhotoArchivesCard({required this.count});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.photo_library_outlined, color: accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                '$count archives photo disponibles',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
