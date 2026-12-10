import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme.dart';
import '../../providers/theme_provider.dart';

class UserSettingsScreen extends ConsumerWidget {
  const UserSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(
        children: [
          if (!kIsWeb) const _NotificationsTile(),
          SwitchListTile(
            secondary: Icon(
                isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
            title: const Text('Mode sombre'),
            value: isDark,
            onChanged: (value) =>
                ref.read(themeModeProvider.notifier).setDark(value),
          ),
          ListTile(
            leading: const Icon(Icons.language_outlined),
            title: const Text('Langue'),
            trailing: Text(
              'Français',
              style: TextStyle(color: AppTheme.accentOf(context)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.graphic_eq_outlined),
            title: const Text('Qualité audio'),
            trailing: Text(
              'Standard',
              style: TextStyle(color: AppTheme.accentOf(context)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Téléchargements'),
            subtitle: Text(
              'Gérer l’espace de stockage',
              style: TextStyle(color: AppTheme.accentOf(context)),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/downloads'),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('À propos de l’application'),
            trailing: Text(
              'Version ${AppConstants.appVersion}',
              style: TextStyle(color: AppTheme.accentOf(context)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Notification permission switch. Turning it off is only possible in the
/// system settings, which this opens; the state is re-read on return.
class _NotificationsTile extends StatefulWidget {
  const _NotificationsTile();

  @override
  State<_NotificationsTile> createState() => _NotificationsTileState();
}

class _NotificationsTileState extends State<_NotificationsTile>
    with WidgetsBindingObserver {
  bool? _enabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final enabled = await NotificationService.areEnabled();
    if (mounted) setState(() => _enabled = enabled);
  }

  Future<void> _toggle(bool on) async {
    if (on) {
      await NotificationService.requestPermission();
    } else {
      await NotificationService.openSettings();
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    return SwitchListTile(
      secondary: Icon(
        enabled == false
            ? Icons.notifications_off_outlined
            : Icons.notifications_outlined,
      ),
      title: const Text('Notifications'),
      value: enabled ?? false,
      onChanged: enabled == null ? null : _toggle,
    );
  }
}
