import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/content_settings_provider.dart';
import '../../core/utils/insets.dart';

/// Blocks are separated by a blank line. A block starting with "## " is a
/// section: that line is its title, the rest its body.
const String defaultPrivacyPolicyText = '''
## Écoute sans compte
Vous pouvez écouter, télécharger et mettre en favori des enseignements sans créer de compte. Vos favoris, votre historique d’écoute et vos téléchargements sont conservés uniquement sur votre appareil, et ne sont jamais envoyés à nos serveurs ni partagés avec qui que ce soit.

## Comptes administrateurs
Seuls les administrateurs qui publient du contenu disposent d’un compte, protégé par mot de passe et, en option, une double authentification (2FA).

## Statistiques anonymes
Le nombre d’écoutes de chaque enseignement est compté de façon globale et anonyme (aucune information sur qui a écouté n’est enregistrée), afin de mettre en avant les enseignements les plus suivis.

## Contenus hébergés à l’extérieur
Les fichiers audio et documents peuvent être hébergés par des services tiers (Supabase, archive.org, Cloudflare). Leur lecture peut donc être soumise aux conditions d’utilisation de ces services.

## Nous contacter
Pour toute question sur vos données ou cette politique, utilisez la page "Nous contacter" du menu Plus.
''';

class PrivacyPolicyScreen extends ConsumerWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textAsync = ref.watch(privacyPolicyTextProvider);
    final text = (textAsync.valueOrNull?.trim().isNotEmpty ?? false)
        ? textAsync.valueOrNull!.trim()
        : defaultPrivacyPolicyText.trim();
    final blocks = text
        .split(RegExp(r'\n\s*\n'))
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Politique de confidentialité')),
      body: ListView(
        padding:
            withBottomInset(context, const EdgeInsets.fromLTRB(16, 8, 16, 32)),
        children: [
          const _Header(),
          const SizedBox(height: 16),
          for (final block in blocks) _PolicySection(block: block),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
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
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.secondary.withValues(alpha: 0.18),
              border: Border.all(
                  color: AppTheme.secondary.withValues(alpha: 0.6), width: 1.5),
            ),
            child: const Icon(Icons.shield_outlined,
                size: 32, color: AppTheme.secondary),
          ),
          const SizedBox(height: 14),
          const Text(
            'Votre vie privée compte pour nous',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            'Voici, simplement, quelles informations sont utilisées et comment elles sont protégées.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

/// One "## Titre" block of the admin-written policy, as a card with an
/// icon picked from its title.
class _PolicySection extends StatelessWidget {
  final String block;

  const _PolicySection({required this.block});

  // First keyword found in the (lowercased) title wins.
  static const _icons = <String, IconData>{
    'compte': Icons.person_off_outlined,
    'téléphone': Icons.smartphone_outlined,
    'appareil': Icons.smartphone_outlined,
    'utilisation': Icons.bar_chart_outlined,
    'statistique': Icons.bar_chart_outlined,
    'internet': Icons.wifi,
    'connexion': Icons.wifi,
    'notification': Icons.notifications_outlined,
    'publicité': Icons.block,
    'revente': Icons.block,
    'partage': Icons.share_outlined,
    'sécurité': Icons.lock_outline,
    'enfant': Icons.family_restroom_outlined,
    'supprimer': Icons.delete_outline,
    'suppression': Icons.delete_outline,
    'modification': Icons.update,
    'contact': Icons.mail_outline,
    'hébergé': Icons.cloud_outlined,
  };

  IconData _iconFor(String? title) {
    final t = (title ?? '').toLowerCase();
    for (final entry in _icons.entries) {
      if (t.contains(entry.key)) return entry.value;
    }
    return Icons.verified_user_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final lines = block.split('\n');
    final hasTitle = lines.first.startsWith('## ');
    final title = hasTitle ? lines.first.substring(3).trim() : null;
    final body = (hasTitle ? lines.skip(1) : lines).join('\n').trim();
    final accent = AppTheme.accentOf(context);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_iconFor(title), size: 22, color: accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) ...[
                      Text(
                        title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (body.isNotEmpty)
                      Text(
                        body,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.55,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.85),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
