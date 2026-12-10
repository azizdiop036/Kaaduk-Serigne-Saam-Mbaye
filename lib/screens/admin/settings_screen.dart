import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'settings/settings_biography_screen.dart';
import 'settings/settings_contact_screen.dart';
import 'settings/settings_privacy_screen.dart';
import 'settings/settings_security_screen.dart';
import 'settings/settings_share_screen.dart';
import 'settings/settings_wave_screen.dart';

/// Admin settings menu; each module has its own screen.
class AdminSettingsScreen extends StatelessWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SettingsModuleCard(
            icon: Icons.volunteer_activism_outlined,
            title: 'Dons (Wave)',
            subtitle: 'Lien de don, activation, texte de la carte',
            accent: accent,
            builder: (_) => const SettingsWaveScreen(),
          ),
          _SettingsModuleCard(
            icon: Icons.person_outline,
            title: 'Biographie',
            subtitle: 'Sous-titre, chiffres, texte, chronologie',
            accent: accent,
            builder: (_) => const SettingsBiographyScreen(),
          ),
          _SettingsModuleCard(
            icon: Icons.mail_outline,
            title: 'Contact',
            subtitle: 'Email, téléphone, localisation, lien rapide',
            accent: accent,
            builder: (_) => const SettingsContactScreen(),
          ),
          _SettingsModuleCard(
            icon: Icons.share_outlined,
            title: 'Partager l\'application',
            subtitle: 'Lien et message de partage',
            accent: accent,
            builder: (_) => const SettingsShareScreen(),
          ),
          _SettingsModuleCard(
            icon: Icons.privacy_tip_outlined,
            title: 'Politique de confidentialité',
            subtitle: 'Texte affiché aux utilisateurs',
            accent: accent,
            builder: (_) => const SettingsPrivacyScreen(),
          ),
          _SettingsModuleCard(
            icon: Icons.security,
            title: 'Sécurité (2FA)',
            subtitle: 'Double authentification sur ce compte',
            accent: accent,
            builder: (_) => const SettingsSecurityScreen(),
          ),
        ],
      ),
    );
  }
}

class _SettingsModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final WidgetBuilder builder;

  const _SettingsModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: builder)),
      ),
    );
  }
}
