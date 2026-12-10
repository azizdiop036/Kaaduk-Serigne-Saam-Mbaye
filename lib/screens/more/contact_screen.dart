import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../providers/content_settings_provider.dart';
import '../../core/utils/insets.dart';

class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(contactEmailProvider).valueOrNull?.trim() ?? '';
    final phone = ref.watch(contactPhoneProvider).valueOrNull?.trim() ?? '';
    final location =
        ref.watch(contactLocationProvider).valueOrNull?.trim() ?? '';
    final quickLinkUrl =
        ref.watch(contactQuickLinkUrlProvider).valueOrNull?.trim() ?? '';
    final quickLinkImage =
        ref.watch(contactQuickLinkImageProvider).valueOrNull?.trim() ?? '';
    final quickLinkLabel =
        ref.watch(contactQuickLinkLabelProvider).valueOrNull?.trim() ?? '';
    final emailImage =
        ref.watch(contactEmailImageProvider).valueOrNull?.trim() ?? '';
    final emailLink =
        ref.watch(contactEmailLinkProvider).valueOrNull?.trim() ?? '';

    final hasAny = quickLinkUrl.isNotEmpty ||
        email.isNotEmpty ||
        phone.isNotEmpty ||
        location.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Nous contacter')),
      body: ListView(
        padding:
            withBottomInset(context, const EdgeInsets.fromLTRB(16, 8, 16, 32)),
        children: [
          const _Header(),
          const SizedBox(height: 20),
          if (!hasAny)
            const _EmptyState()
          else ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                'Nous joindre',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (quickLinkUrl.isNotEmpty)
              _ContactTile(
                iconColor: const Color(0xFF25D366),
                icon: Icons.chat_bubble,
                imageUrl: quickLinkImage,
                title: quickLinkLabel.isNotEmpty
                    ? quickLinkLabel
                    : 'Discuter avec nous',
                subtitle: quickLinkLabel.isNotEmpty ? null : quickLinkUrl,
                action: 'Ouvrir',
                onTap: () => launchUrl(Uri.parse(quickLinkUrl),
                    mode: LaunchMode.externalApplication),
              ),
            if (email.isNotEmpty)
              _ContactTile(
                iconColor: Colors.orange,
                icon: Icons.alternate_email,
                imageUrl: emailImage,
                defaultAsset: AppConstants.gmailIconAsset,
                title: 'Envoyer un e-mail',
                subtitle: email,
                action: 'Écrire',
                copyValue: email,
                onTap: () => launchUrl(
                  emailLink.isNotEmpty
                      ? Uri.parse(emailLink)
                      : Uri.parse('mailto:$email'),
                  mode: emailLink.isNotEmpty
                      ? LaunchMode.externalApplication
                      : LaunchMode.platformDefault,
                ),
              ),
            if (phone.isNotEmpty)
              _ContactTile(
                iconColor: Colors.blueAccent,
                icon: Icons.call,
                title: 'Appeler',
                subtitle: phone,
                action: 'Appeler',
                copyValue: phone,
                onTap: () =>
                    launchUrl(Uri.parse('tel:${phone.replaceAll(' ', '')}')),
              ),
            if (location.isNotEmpty)
              _ContactTile(
                iconColor: AppTheme.accentOf(context),
                icon: Icons.location_on,
                title: 'Notre localisation',
                subtitle: location,
                action: 'Voir',
                copyValue: location,
                // Opens the address in the phone's maps app (or the browser).
                onTap: () => launchUrl(
                  Uri.https('www.google.com', '/maps/search/',
                      {'api': '1', 'query': location}),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'Astuce : appuyez longuement sur l\'e-mail, le téléphone ou l\'adresse pour le copier.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.55),
                  ),
            ),
          ],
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
            child: const Icon(Icons.forum_outlined,
                size: 30, color: AppTheme.secondary),
          ),
          const SizedBox(height: 14),
          const Text(
            'Une question ? Une suggestion ?',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            'Nous vous répondons avec plaisir.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, color: Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.info_outline,
                size: 32, color: AppTheme.accentOf(context)),
            const SizedBox(height: 10),
            const Text(
              'Les coordonnées seront bientôt disponibles.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Contact card with an icon or image, a title, a subtitle and an action.
/// A long press copies [copyValue].
class _ContactTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String? imageUrl;
  final String? defaultAsset;
  final String title;
  final String? subtitle;
  final String? action;
  final String? copyValue;
  final VoidCallback? onTap;

  const _ContactTile({
    required this.icon,
    required this.iconColor,
    this.imageUrl,
    this.defaultAsset,
    required this.title,
    this.subtitle,
    this.action,
    this.copyValue,
    this.onTap,
  });

  Future<void> _copy(BuildContext context) async {
    final value = copyValue;
    if (value == null) return;
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Copié : $value'),
            duration: const Duration(seconds: 2)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    Widget leading;
    if (hasImage) {
      leading = Image.network(
        imageUrl!,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) =>
            _IconBadge(icon: icon, color: iconColor),
      );
    } else if (defaultAsset != null) {
      leading =
          Image.asset(defaultAsset!, width: 48, height: 48, fit: BoxFit.cover);
    } else {
      leading = _IconBadge(icon: icon, color: iconColor);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: copyValue == null ? null : () => _copy(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(12), child: leading),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            height: 1.2),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Theme.of(context).hintColor,
                              fontSize: 13.5),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onTap != null && action != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      action!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        // Darker in light mode for contrast.
                        color: Theme.of(context).brightness == Brightness.dark
                            ? accent
                            : const Color(0xFF8A6A1F),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _IconBadge({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
