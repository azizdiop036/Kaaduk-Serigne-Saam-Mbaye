import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/notification_service.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../models/app_notification.dart';
import '../../providers/notifications_provider.dart';
import '../../core/utils/insets.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with WidgetsBindingObserver {
  // Read before marking everything as seen, to flag new notifications.
  final DateTime? _lastSeenAt = NotificationService.lastSeenAt();

  /// Null until checked; false shows the "disabled" banner.
  bool? _enabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(
        () => ref.read(notificationsControllerProvider).markSeen());
    _checkEnabled();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Re-checks the permission when returning from the system settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkEnabled();
  }

  Future<void> _checkEnabled() async {
    if (kIsWeb) return;
    final enabled = await NotificationService.areEnabled();
    if (mounted) setState(() => _enabled = enabled);
  }

  Future<void> _enable() async {
    await NotificationService.requestPermission();
    await _checkEnabled();
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(listenerNotificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Column(
        children: [
          if (_enabled == false) _DisabledBanner(onTap: _enable),
          Expanded(
              child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(notificationsProvider);
              await ref.read(listenerNotificationsProvider.future);
            },
            child: notificationsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => _Message(
                icon: Icons.cloud_off_outlined,
                title: friendlyErrorMessage(err),
              ),
              data: (notifications) {
                if (notifications.isEmpty) {
                  return const _Message(
                    icon: Icons.notifications_off_outlined,
                    title: 'Aucune notification pour le moment',
                    subtitle:
                        'Vous serez prévenu ici des nouveaux enseignements et des annonces.',
                  );
                }
                final sorted = [...notifications]
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                final children = <Widget>[];
                String? currentDay;
                for (final n in sorted) {
                  final day = _dayLabel(n.createdAt.toLocal());
                  if (day != currentDay) {
                    currentDay = day;
                    children.add(_DayHeader(label: day));
                  }
                  children.add(_NotificationCard(
                    notification: n,
                    isNew:
                        _lastSeenAt == null || n.createdAt.isAfter(_lastSeenAt),
                  ));
                }
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: withBottomInset(
                      context, const EdgeInsets.fromLTRB(16, 4, 16, 24)),
                  children: children,
                );
              },
            ),
          )),
        ],
      ),
    );
  }
}

const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// "Aujourd'hui", "Hier", or "12 septembre 2026".
String _dayLabel(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Aujourd\'hui';
  if (diff == 1) return 'Hier';
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// "À l'instant", "il y a 12 min", "il y a 3 h" today; otherwise "14:32".
String _timeLabel(DateTime date) {
  final local = date.toLocal();
  final diff = DateTime.now().difference(local);
  if (diff.inMinutes < 1) return 'À l\'instant';
  if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
  if (diff.inHours < 6) return 'il y a ${diff.inHours} h';
  final h = local.hour.toString().padLeft(2, '0');
  final m = local.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

class _DayHeader extends StatelessWidget {
  final String label;
  const _DayHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppTheme.accentOf(context),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final AppNotification notification;
  final bool isNew;

  const _NotificationCard({required this.notification, required this.isNew});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final theme = Theme.of(context);
    final link = NotificationService.linkForThisPlatform(notification.linkUrl);
    final isUpdate = NotificationService.isStoreLink(notification.linkUrl);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: isNew ? BorderSide(color: accent, width: 1.2) : BorderSide.none,
        ),
        child: InkWell(
          onTap: link == null ? null : () => NotificationService.openLink(link),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isNew
                        ? Icons.notifications_active
                        : Icons.notifications_none,
                    color: accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _timeLabel(notification.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                      if (notification.body.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          notification.body.trim(),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                      if (link != null) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          icon: Icon(
                            isUpdate ? Icons.system_update : Icons.open_in_new,
                            size: 18,
                          ),
                          label: Text(
                            isUpdate ? 'Mettre à jour' : 'Ouvrir le lien',
                          ),
                          onPressed: () => NotificationService.openLink(link),
                        ),
                      ],
                      if (isNew) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Nouveau',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown while notifications are blocked. Tapping requests the permission
/// or opens the system settings.
class _DisabledBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _DisabledBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.secondary.withValues(alpha: 0.18),
                  ),
                  child: const Icon(
                    Icons.notifications_off_rounded,
                    color: AppTheme.secondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notifications désactivées',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Touchez pour être prévenu des nouveaux enseignements.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Activer',
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Empty or error state that still supports pull-to-refresh.
class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const _Message({required this.icon, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding:
          withBottomInset(context, const EdgeInsets.fromLTRB(32, 80, 32, 32)),
      children: [
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: accent.withValues(alpha: 0.14)),
            child: Icon(icon, size: 38, color: accent),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.65),
                ),
          ),
        ],
      ],
    );
  }
}
