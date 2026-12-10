import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../providers/content_settings_provider.dart';
import '../../core/utils/insets.dart';

const String _defaultShareLink = 'https://kaddugserignesaam.com';
const String _defaultShareMessage =
    'Découvre "Kaddug Seriñ Saam Mbay", l’application dédiée aux enseignements '
    'de Seriñ Saam Mbay : $_defaultShareLink';

class ShareAppScreen extends ConsumerWidget {
  const ShareAppScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shareLink =
        ref.watch(shareLinkProvider).valueOrNull?.trim().isNotEmpty ?? false
            ? ref.watch(shareLinkProvider).valueOrNull!.trim()
            : _defaultShareLink;
    final shareMessage =
        ref.watch(shareMessageProvider).valueOrNull?.trim().isNotEmpty ?? false
            ? ref.watch(shareMessageProvider).valueOrNull!.trim()
            : _defaultShareMessage;

    return Scaffold(
      appBar: AppBar(title: const Text('Partager l’application')),
      body: ListView(
        padding: withBottomInset(context, const EdgeInsets.all(16)),
        children: [
          const Text(
            'Partagez Kaddug Seriñ Saam Mbay',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Aidez-nous à faire connaître les enseignements de Seriñ Saam Mbay.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ShareButton(
                color: const Color(0xFF25D366),
                icon: Icons.chat,
                label: 'WhatsApp',
                onTap: () => launchUrl(
                  Uri.parse(
                      'https://wa.me/?text=${Uri.encodeComponent(shareMessage)}'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              _ShareButton(
                color: const Color(0xFF1877F2),
                icon: Icons.facebook,
                label: 'Facebook',
                onTap: () => launchUrl(
                  Uri.parse(
                    'https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(shareLink)}',
                  ),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              _ShareButton(
                color: const Color(0xFF29A9EA),
                icon: Icons.send,
                label: 'Telegram',
                onTap: () => launchUrl(
                  Uri.parse(
                    'https://t.me/share/url?url=${Uri.encodeComponent(shareLink)}&text=${Uri.encodeComponent(shareMessage)}',
                  ),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            icon: const Icon(Icons.link),
            label: const Text('Copier le lien'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: shareLink));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Lien copié.')),
                );
              }
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.more_horiz),
            label: const Text('Plus'),
            onPressed: () =>
                SharePlus.instance.share(ShareParams(text: shareMessage)),
          ),
        ],
      ),
    );
  }
}

class _ShareButton extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShareButton({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 56,
              height: 56,
              child: Icon(icon, color: Colors.white, size: 26),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: TextStyle(fontSize: 12, color: AppTheme.accentOf(context))),
      ],
    );
  }
}
