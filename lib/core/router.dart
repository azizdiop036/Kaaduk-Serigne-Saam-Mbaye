import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../screens/admin/action_log_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/admin/admin_login_screen.dart';
import '../screens/admin/manage_admins_screen.dart';
import '../screens/admin/manage_audio_screen.dart';
import '../screens/admin/manage_categories_screen.dart';
import '../screens/admin/manage_notifications_screen.dart';
import '../screens/admin/manage_quran_links_screen.dart';
import '../screens/admin/manage_announcements_screen.dart';
import '../screens/admin/manage_xassida_screen.dart';
import '../screens/admin/settings_screen.dart';
import '../screens/biography/biography_screen.dart';
import '../screens/downloads/downloads_screen.dart';
import '../screens/favorites/favorites_screen.dart';
import '../screens/history/history_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/root_scaffold.dart';
import '../screens/library/library_screen.dart';
import '../screens/more/contact_screen.dart';
import '../screens/more/plus_screen.dart';
import '../screens/more/privacy_policy_screen.dart';
import '../screens/more/share_app_screen.dart';
import '../screens/more/user_settings_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/player/player_screen.dart';
import '../screens/player/shared_audio_screen.dart';
import '../screens/quran/quran_surah_detail_screen.dart';
import '../screens/quran/quran_surah_list_screen.dart';
import '../screens/search/search_screen.dart';
import '../screens/tasbih/tasbih_screen.dart';
import '../screens/xassida/pdf_viewer_screen.dart';
import '../screens/xassida/xassida_screen.dart';
import '../widgets/admin_inactivity_guard.dart';

/// Re-runs the router redirect when the admin's auth state changes.
class _AdminAuthRefreshNotifier extends ChangeNotifier {
  _AdminAuthRefreshNotifier(Ref ref) {
    ref.listen(currentAdminProvider, (previous, next) {
      notifyListeners();
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AdminAuthRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final goingToAdmin = state.matchedLocation.startsWith('/admin');
      final goingToLogin = state.matchedLocation == '/admin/login';
      if (!goingToAdmin) return null;

      final adminAsync = ref.read(currentAdminProvider);
      // Still loading: wait for the next refresh.
      if (adminAsync.isLoading) return null;

      final admin = adminAsync.valueOrNull;
      if (admin == null && !goingToLogin) return '/admin/login';
      if (admin != null && goingToLogin) return '/admin';
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => RootScaffold(child: child),
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(
            path: '/library',
            builder: (context, state) => const LibraryScreen(),
          ),
          GoRoute(
            path: '/tasbih',
            builder: (context, state) => const TasbihScreen(),
          ),
          GoRoute(
            path: '/quran',
            builder: (context, state) => const QuranSurahListScreen(),
          ),
          GoRoute(
            path: '/plus',
            builder: (context, state) => const PlusScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/favorites',
        builder: (context, state) => const FavoritesScreen(),
      ),
      GoRoute(
        path: '/downloads',
        builder: (context, state) => const DownloadsScreen(),
      ),
      GoRoute(
        path: '/player',
        builder: (context, state) => const PlayerScreen(),
      ),
      // Shared audio links (AppConstants.audioShareUrl).
      GoRoute(
        path: '/audio/:id',
        builder: (context, state) =>
            SharedAudioScreen(audioId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const HistoryScreen(),
      ),
      GoRoute(
        path: '/biography',
        builder: (context, state) => const BiographyScreen(),
      ),
      GoRoute(
        path: '/quran/:surahNumber',
        builder: (context, state) => QuranSurahDetailScreen(
          surahNumber: int.parse(state.pathParameters['surahNumber']!),
          initialAyah: int.tryParse(state.uri.queryParameters['ayah'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/xassida',
        builder: (context, state) => const XassidaScreen(),
      ),
      GoRoute(
        path: '/xassida/reader',
        builder: (context, state) {
          final args = state.extra as Map<String, String>;
          return PdfViewerScreen(
              filePath: args['filePath']!, title: args['title']!);
        },
      ),
      GoRoute(
        path: '/contact',
        builder: (context, state) => const ContactScreen(),
      ),
      GoRoute(
        path: '/privacy-policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
      GoRoute(
        path: '/share-app',
        builder: (context, state) => const ShareAppScreen(),
      ),
      GoRoute(
        path: '/user-settings',
        builder: (context, state) => const UserSettingsScreen(),
      ),
      GoRoute(
        path: '/admin/login',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AdminInactivityGuard(child: child),
        routes: [
          GoRoute(
            path: '/admin',
            builder: (context, state) => const AdminDashboardScreen(),
            routes: [
              GoRoute(
                path: 'audio',
                builder: (context, state) => ManageAudioScreen(
                    initialEditAudioId: state.extra as String?),
              ),
              GoRoute(
                path: 'categories',
                builder: (context, state) => const ManageCategoriesScreen(),
              ),
              GoRoute(
                path: 'admins',
                builder: (context, state) => const ManageAdminsScreen(),
              ),
              GoRoute(
                path: 'logs',
                builder: (context, state) => const ActionLogScreen(),
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) => const AdminSettingsScreen(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (context, state) => const ManageNotificationsScreen(),
              ),
              GoRoute(
                path: 'quran-links',
                builder: (context, state) => const ManageQuranLinksScreen(),
              ),
              GoRoute(
                path: 'xassida',
                builder: (context, state) => const ManageXassidaScreen(),
              ),
              GoRoute(
                path: 'announcements',
                builder: (context, state) => const ManageAnnouncementsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
