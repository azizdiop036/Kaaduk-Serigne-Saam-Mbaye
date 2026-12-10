import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'admin_provider.dart';
import 'auth_provider.dart';
import 'biography_provider.dart';
import 'content_settings_provider.dart';
import 'library_provider.dart';
import 'notifications_provider.dart';
import 'xassidas_provider.dart';

/// Refreshes server data when the device reconnects, so offline screens
/// switch back to live data on their own.
///
/// The debounce and the extra retry cover the delay between the network
/// being reported as connected and the internet being reachable.
class ConnectivityRefreshController {
  ConnectivityRefreshController(this._ref) {
    _sub = Connectivity().onConnectivityChanged.listen(_onChanged);
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  /// Refreshes audio lists when the app returns to the foreground. Throttled,
  /// since opening the notification shade also triggers a resume.
  void _onResume() {
    final now = DateTime.now();
    if (now.difference(_lastResumeRefresh) < const Duration(seconds: 30)) {
      return;
    }
    _lastResumeRefresh = now;
    _ref.invalidate(publishedAudiosProvider);
    _ref.invalidate(mostPlayedAudiosProvider);
    _ref.invalidate(categoriesProvider);
    _ref.invalidate(announcementsProvider);
  }

  final Ref _ref;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _debounce;
  Timer? _retry;
  bool _wasOnline = true; // avoid a spurious refresh right at app startup
  late final AppLifecycleListener _lifecycle;
  DateTime _lastResumeRefresh = DateTime.now();

  void _onChanged(List<ConnectivityResult> results) {
    final isOnline = !results.contains(ConnectivityResult.none);
    if (!_wasOnline && isOnline) {
      _debounce?.cancel();
      _retry?.cancel();
      _debounce = Timer(const Duration(seconds: 2), () {
        _refresh();
        _retry = Timer(const Duration(seconds: 5), _refresh);
      });
    }
    _wasOnline = isOnline;
  }

  void _refresh() {
    _ref.invalidate(publishedAudiosProvider);
    _ref.invalidate(mostPlayedAudiosProvider);
    _ref.invalidate(categoriesProvider);
    _ref.invalidate(seriesProvider);
    _ref.invalidate(xassidasProvider);
    _ref.invalidate(quranLinksProvider);
    _ref.invalidate(announcementsProvider);
    _ref.invalidate(notificationsProvider);
    _ref.invalidate(currentAdminProvider);
    _ref.invalidate(biographyTextProvider);
    _ref.invalidate(biographySubtitleProvider);
    _ref.invalidate(biographyTeachingsLabelProvider);
    _ref.invalidate(biographySeriesLabelProvider);
    _ref.invalidate(biographyChronologyProvider);
    _ref.invalidate(biographyPhotoArchivesProvider);
    _ref.invalidate(contactEmailProvider);
    _ref.invalidate(contactPhoneProvider);
    _ref.invalidate(contactLocationProvider);
    _ref.invalidate(shareLinkProvider);
    _ref.invalidate(shareMessageProvider);
    _ref.invalidate(privacyPolicyTextProvider);
  }

  void dispose() {
    _sub?.cancel();
    _lifecycle.dispose();
    _debounce?.cancel();
    _retry?.cancel();
  }
}

/// Watched once at the app root.
final connectivityRefreshControllerProvider =
    Provider<ConnectivityRefreshController>((ref) {
  final controller = ConnectivityRefreshController(ref);
  ref.onDispose(controller.dispose);
  return controller;
});
