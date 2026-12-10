import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../providers/content_settings_provider.dart';

/// Where the Quran text, translation and recitations come from. Tanzil's
/// license requires citing it; the others are credited the same way.
void showQuranSources(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _QuranSourcesSheet(),
  );
}

class _QuranSourcesSheet extends ConsumerWidget {
  const _QuranSourcesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(contactEmailProvider).valueOrNull?.trim();
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text('Sources du Coran', style: textTheme.titleLarge),
            const SizedBox(height: 16),
            const _Source(
              title: 'Texte arabe — Hafs \'an \'Asim',
              lines: [
                'Texte uthmani de Tanzil, reproduit sans modification. '
                    '© 2007-2021 Tanzil Project, licence Creative Commons '
                    'Attribution 3.0. Mises à jour du texte sur tanzil.net.',
                'Police Amiri Quran (licence libre SIL OFL).',
              ],
              link: ('tanzil.net', 'https://tanzil.net'),
            ),
            const _Source(
              title: 'Texte arabe — Warsh \'an Nafi\'',
              lines: [
                'Texte et police officiels du Complexe du Roi Fahd pour '
                    'l\'impression du Noble Coran (Médine), version 10, '
                    'avec la numérotation et les pages du Mushaf Warsh.',
              ],
              // No link: qurancomplex.gov.sa is not reachable from abroad.
            ),
            const _Source(
              title: 'Traduction française',
              lines: [
                'Traduction du sens par Muhammad Hamidullah, diffusée par '
                    'Tanzil (usage non commercial). Une traduction '
                    'n\'est pas le Coran : elle en rend le sens.',
              ],
            ),
            const _Source(
              title: 'Récitations',
              lines: [
                'Hafs : Mahmoud Khalil Al-Husary (Islamic Network).',
                'Warsh : Laayoun El Kouchi (mp3quran.net).',
              ],
            ),
            const _Source(
              title: 'Pages du Mushaf',
              lines: [
                'Hafs : découpage du Mushaf de Médine (AlQuran Cloud).',
                'Warsh : découpage du Mushaf Warsh du Complexe du Roi Fahd.',
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Vous avez remarqué une erreur dans le texte, la traduction ou '
              'la récitation ? Signalez-la-nous pour que nous la corrigions.',
              style: textTheme.bodyMedium,
            ),
            if (email != null && email.isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.mail_outline),
                label: const Text('Signaler une erreur'),
                onPressed: () => launchUrl(
                  Uri(
                    scheme: 'mailto',
                    path: email,
                    query:
                        'subject=${Uri.encodeComponent('Erreur dans le Coran')}',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Source extends StatelessWidget {
  final String title;
  final List<String> lines;
  final (String, String)? link;

  const _Source({required this.title, required this.lines, this.link});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: textTheme.titleSmall?.copyWith(color: accent)),
          const SizedBox(height: 4),
          for (final line in lines) Text(line, style: textTheme.bodyMedium),
          if (link case (final label, final url))
            InkWell(
              onTap: () => launchUrl(Uri.parse(url),
                  mode: LaunchMode.externalApplication),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  label,
                  style: textTheme.bodyMedium?.copyWith(
                    color: accent,
                    decoration: TextDecoration.underline,
                    decorationColor: accent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
