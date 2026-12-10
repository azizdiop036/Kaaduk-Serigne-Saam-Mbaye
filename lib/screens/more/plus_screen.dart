import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/theme_provider.dart';

class PlusScreen extends ConsumerWidget {
  const PlusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final accent = AppTheme.accentOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plus'),
        actions: [
          IconButton(
            icon: Icon(isDark ? Icons.dark_mode : Icons.light_mode_outlined),
            tooltip: isDark ? 'Passer en mode clair' : 'Passer en mode sombre',
            onPressed: () =>
                ref.read(themeModeProvider.notifier).setDark(!isDark),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const _SectionLabel('Contenu'),
          _MenuCard(
            children: [
              _MenuTile(
                leading: ClipOval(
                  child: Image.asset(
                    AppConstants.logoAsset,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                  ),
                ),
                title: 'Biographie de Seriñ Saam Mbay',
                onTap: () => context.push('/biography'),
              ),
              _MenuTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    // White artwork: needs a background in light mode.
                    color: isDark ? null : AppTheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Image.asset(
                    AppConstants.xassidaSmallIconAsset,
                    fit: BoxFit.contain,
                  ),
                ),
                title: 'Xassida',
                onTap: () => context.push('/xassida'),
              ),
              _MenuTile(
                leading: _MenuIcon(Icons.favorite_border, accent: accent),
                title: 'Favoris',
                onTap: () => context.push('/favorites'),
                isLast: true,
              ),
            ],
          ),
          const _SectionLabel('Mon activité'),
          _MenuCard(
            children: [
              _MenuTile(
                leading: Badge(
                  label: Text('$unreadCount'),
                  isLabelVisible: unreadCount > 0,
                  child:
                      _MenuIcon(Icons.notifications_outlined, accent: accent),
                ),
                title: 'Notifications',
                onTap: () => context.push('/notifications'),
              ),
              _MenuTile(
                leading: _MenuIcon(Icons.download_outlined, accent: accent),
                title: 'Téléchargements',
                onTap: () => context.push('/downloads'),
              ),
              _MenuTile(
                leading: _MenuIcon(Icons.history, accent: accent),
                title: 'Historique',
                onTap: () => context.push('/history'),
                isLast: true,
              ),
            ],
          ),
          const _SectionLabel('Application'),
          _MenuCard(
            children: [
              _MenuTile(
                leading: _MenuIcon(Icons.settings_outlined, accent: accent),
                title: 'Paramètres',
                onTap: () => context.push('/user-settings'),
              ),
              _MenuTile(
                leading: _MenuIcon(Icons.privacy_tip_outlined, accent: accent),
                title: 'Politique de confidentialité',
                onTap: () => context.push('/privacy-policy'),
              ),
              _MenuTile(
                leading: _MenuIcon(Icons.mail_outline, accent: accent),
                title: 'Nous contacter',
                onTap: () => context.push('/contact'),
                isLast: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Header of a group of menu entries.
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppTheme.accentOf(context).withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

/// Card grouping the entries of a section.
class _MenuCard extends StatelessWidget {
  final List<Widget> children;
  const _MenuCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.accentOf(context).withValues(alpha: 0.16),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

/// Material icon on a colored badge, for entries without custom artwork.
class _MenuIcon extends StatelessWidget {
  final IconData icon;
  final Color accent;
  const _MenuIcon(this.icon, {required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: accent, size: 21),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final VoidCallback onTap;
  final bool isLast;
  const _MenuTile({
    required this.leading,
    required this.title,
    required this.onTap,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: leading,
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: onTap,
        ),
        if (!isLast)
          Padding(
            padding: const EdgeInsets.only(left: 72),
            child: Divider(
              height: 1,
              color: AppTheme.accentOf(context).withValues(alpha: 0.12),
            ),
          ),
      ],
    );
  }
}
