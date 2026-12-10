import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';
import '../../models/admin_profile.dart';
import '../../models/audio_teaching.dart';
import '../../models/category.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/xassidas_provider.dart';
import '../../widgets/permission_gate.dart';

/// Width above which the dashboard uses the desktop layout.
const double _webLayoutBreakpoint = 800;

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminAsync = ref.watch(currentAdminProvider);
    final isWide = MediaQuery.sizeOf(context).width >= _webLayoutBreakpoint;

    return Scaffold(
      appBar: isWide
          ? null
          : AppBar(
              title: const Text('Tableau de bord admin'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: () async {
                    await ref.read(authControllerProvider).signOut();
                    if (context.mounted) context.go('/');
                  },
                ),
              ],
            ),
      body: adminAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(friendlyErrorMessage(err))),
        data: (admin) {
          if (admin == null) {
            return const Center(child: Text('Accès non autorisé.'));
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= _webLayoutBreakpoint) {
                // Always light: the dashboard uses a fixed cream background.
                return Theme(
                    data: AppTheme.light, child: _WebDashboard(admin: admin));
              }
              return _MobileDashboard(admin: admin);
            },
          );
        },
      ),
    );
  }
}

// Mobile layout.

class _MobileDashboard extends ConsumerWidget {
  final AdminProfile admin;
  const _MobileDashboard({required this.admin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audiosAsync = ref.watch(allAudiosForAdminProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Connecté(e) en tant que ${admin.displayName} (${admin.role})'),
        const SizedBox(height: 16),
        audiosAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
          data: (audios) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat(label: 'Total', value: audios.length),
                  _Stat(
                    label: 'Publiés',
                    value: audios.where((a) => a.status == 'published').length,
                  ),
                  _Stat(
                    label: 'Corbeille',
                    value: audios.where((a) => a.status == 'trash').length,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _AdminTile(
          icon: Icons.audiotrack,
          label: 'Gestion des audios',
          onTap: () => context.push('/admin/audio'),
        ),
        _AdminTile(
          icon: Icons.category,
          label: 'Gestion des catégories',
          onTap: () => context.push('/admin/categories'),
        ),
        PermissionGate(
          allow: (a) => a.canManageAudio,
          child: _AdminTile(
            icon: Icons.menu_book,
            label: 'Liens Coran ↔ enseignements',
            onTap: () => context.push('/admin/quran-links'),
          ),
        ),
        PermissionGate(
          allow: (a) => a.canManageAudio,
          child: _AdminTile(
            icon: Icons.auto_stories_outlined,
            label: 'Gestion des Xassida (PDF)',
            onTap: () => context.push('/admin/xassida'),
          ),
        ),
        _AdminTile(
          icon: Icons.notifications_outlined,
          label: 'Notifications',
          onTap: () => context.push('/admin/notifications'),
        ),
        _AdminTile(
          icon: Icons.campaign_outlined,
          label: 'Annonces (accueil)',
          onTap: () => context.push('/admin/announcements'),
        ),
        PermissionGate(
          allow: (a) => a.canManageAdmins,
          child: _AdminTile(
            icon: Icons.people,
            label: 'Gestion des administrateurs',
            onTap: () => context.push('/admin/admins'),
          ),
        ),
        PermissionGate(
          allow: (a) => a.canViewLogs,
          child: _AdminTile(
            icon: Icons.receipt_long,
            label: 'Journal des actions',
            onTap: () => context.push('/admin/logs'),
          ),
        ),
        PermissionGate(
          allow: (a) => a.canManageSettings,
          child: _AdminTile(
            icon: Icons.settings,
            label: 'Paramètres (Wave, dons)',
            onTap: () => context.push('/admin/settings'),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('$value', style: Theme.of(context).textTheme.headlineMedium),
        Text(label),
      ],
    );
  }
}

class _AdminTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _AdminTile(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

// Desktop layout: sidebar, stat cards and audio table.

class _WebDashboard extends ConsumerWidget {
  final AdminProfile admin;
  const _WebDashboard({required this.admin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sidebar(admin: admin),
        Expanded(
          child: Container(
            color: AppTheme.background,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: SingleChildScrollView(
              child: _DashboardContent(admin: admin),
            ),
          ),
        ),
      ],
    );
  }
}

class _Sidebar extends ConsumerWidget {
  final AdminProfile admin;
  const _Sidebar({required this.admin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: 200,
      color: AppTheme.primary,
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(
              'Kaddug Admin',
              style: TextStyle(
                color: AppTheme.accentOf(context),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SidebarItem(
            icon: Icons.dashboard_outlined,
            label: 'Tableau de bord',
            selected: true,
            onTap: () {},
          ),
          _SidebarItem(
            icon: Icons.headphones_outlined,
            label: 'Audios',
            onTap: () => context.push('/admin/audio'),
          ),
          _SidebarItem(
            icon: Icons.category_outlined,
            label: 'Catégories',
            onTap: () => context.push('/admin/categories'),
          ),
          _SidebarItem(
            icon: Icons.notifications_outlined,
            label: 'Notifications',
            onTap: () => context.push('/admin/notifications'),
          ),
          _SidebarItem(
            icon: Icons.campaign_outlined,
            label: 'Annonces',
            onTap: () => context.push('/admin/announcements'),
          ),
          if (admin.canManageAdmins)
            _SidebarItem(
              icon: Icons.people_outline,
              label: 'Administrateurs',
              onTap: () => context.push('/admin/admins'),
            ),
          if (admin.canViewLogs)
            _SidebarItem(
              icon: Icons.receipt_long_outlined,
              label: 'Journal',
              onTap: () => context.push('/admin/logs'),
            ),
          const Divider(
              color: Colors.white24, height: 24, indent: 20, endIndent: 20),
          if (admin.canManageAudio) ...[
            _SidebarItem(
              icon: Icons.auto_stories_outlined,
              label: 'Xassida',
              onTap: () => context.push('/admin/xassida'),
            ),
            _SidebarItem(
              icon: Icons.menu_book_outlined,
              label: 'Liens Coran',
              onTap: () => context.push('/admin/quran-links'),
            ),
          ],
          if (admin.canManageSettings)
            _SidebarItem(
              icon: Icons.settings_outlined,
              label: 'Paramètres',
              onTap: () => context.push('/admin/settings'),
            ),
          const Spacer(),
          _SidebarItem(
            icon: Icons.logout,
            label: 'Déconnexion',
            onTap: () async {
              await ref.read(authControllerProvider).signOut();
              if (context.mounted) context.go('/');
            },
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 18, color: selected ? Colors.white : Colors.white70),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: selected ? Colors.white : Colors.white70,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardContent extends ConsumerWidget {
  final AdminProfile admin;
  const _DashboardContent({required this.admin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audiosAsync = ref.watch(allAudiosForAdminProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final xassidasAsync = ref.watch(xassidasProvider);

    final publishedCount = audiosAsync.valueOrNull
            ?.where((a) => a.status == AudioStatus.published)
            .length ??
        0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Explicit colors: the panel is always on a light background.
        const Text(
          'Tableau de bord',
          style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary),
        ),
        const SizedBox(height: 4),
        Text(
          'Connecté(e) en tant que ${admin.displayName} (${admin.role})',
          style: const TextStyle(fontSize: 14, color: Colors.black87),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatCard(label: 'Audios publiés', value: '$publishedCount'),
            _StatCard(
              label: 'Catégories',
              value: categoriesAsync.valueOrNull == null
                  ? '—'
                  : '${categoriesAsync.valueOrNull!.length}',
            ),
            _StatCard(
              label: 'Xassida',
              value: xassidasAsync.valueOrNull == null
                  ? '—'
                  : '${xassidasAsync.valueOrNull!.length}',
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              audiosAsync.valueOrNull == null
                  ? 'Gestion des audios'
                  : 'Gestion des audios (${audiosAsync.valueOrNull!.length})',
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Ajouter un audio',
                  style: TextStyle(fontSize: 14)),
              onPressed: () => context.push('/admin/audio'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        audiosAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Text(friendlyErrorMessage(err)),
          data: (audios) {
            return _AudioTable(
              audios: audios,
              categories: categoriesAsync.valueOrNull ?? const [],
              canManage: admin.canManageAudio,
            );
          },
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE4DCC7), width: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: Colors.black87)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary),
          ),
        ],
      ),
    );
  }
}

class _AudioTable extends ConsumerWidget {
  final List<AudioTeaching> audios;
  final List<Category> categories;
  final bool canManage;

  const _AudioTable(
      {required this.audios,
      required this.categories,
      required this.canManage});

  String _categoryNames(List<String> categoryIds) {
    if (categoryIds.isEmpty) return '—';
    final names = <String>[];
    for (final id in categoryIds) {
      final match = categories.where((c) => c.id == id);
      if (match.isNotEmpty) names.add(match.first.name);
    }
    return names.isEmpty ? '—' : names.join(', ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(adminControllerProvider);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE4DCC7), width: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      // A horizontal scroll view gives an unbounded width, so the available
      // width is measured here and passed down.
      child: LayoutBuilder(
        builder: (context, outer) {
          final contentWidth = outer.maxWidth < 560 ? 560.0 : outer.maxWidth;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: contentWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: const Color(0xFFEFE7D2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: const Row(
                      children: [
                        Expanded(
                            flex: 2,
                            child: Text('Titre',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87))),
                        Expanded(
                            child: Text('Catégorie',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87))),
                        Expanded(
                            child: Text('Statut',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87))),
                        Expanded(
                            child: Text('Écoutes',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87))),
                        Expanded(
                            child: Text('Actions',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87))),
                      ],
                    ),
                  ),
                  if (audios.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Aucun audio pour le moment.',
                        style: TextStyle(color: Colors.black),
                      ),
                    ),
                  for (final audio in audios)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: const BoxDecoration(
                        border: Border(
                            top: BorderSide(
                                color: Color(0xFFE4DCC7), width: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              audio.title,
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.primary,
                                  fontWeight: FontWeight.w500),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _categoryNames(audio.categoryIds),
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.black87),
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _StatusBadge(status: audio.status),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${audio.playCount}',
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.primary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                IconButton(
                                  color: AppTheme.primary,
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 20),
                                  tooltip: 'Modifier',
                                  onPressed: canManage
                                      ? () => context.push('/admin/audio',
                                          extra: audio.id)
                                      : null,
                                ),
                                IconButton(
                                  color: const Color(0xFFA31515),
                                  icon: const Icon(Icons.delete_outline,
                                      size: 20),
                                  tooltip: 'Mettre à la corbeille',
                                  onPressed: canManage &&
                                          audio.status != AudioStatus.trash
                                      ? () => controller.moveToTrash(audio.id)
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;
    late String label;
    switch (status) {
      case AudioStatus.published:
        bg = const Color(0xFFEAF3DE);
        fg = const Color(0xFF3B6D11);
        label = 'Publié';
        break;
      case AudioStatus.trash:
        bg = const Color(0xFFFBE4E4);
        fg = const Color(0xFFA31515);
        label = 'Corbeille';
        break;
      default:
        bg = const Color(0xFFFAEEDA);
        fg = const Color(0xFF854F0B);
        label = 'Brouillon';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label,
          style:
              TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w700)),
    );
  }
}
