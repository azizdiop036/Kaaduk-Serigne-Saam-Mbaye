import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/app_notification.dart';
import '../constants.dart';
import '../firebase_options.dart';
import 'local_store.dart';
import 'supabase_service.dart';

/// Delivers admin announcements in two ways:
/// - push through Firebase Cloud Messaging (topic [pushTopic]), sent by the
///   `send-push` Supabase function, which works with the app closed
///   (Android only for now);
/// - Supabase Realtime while the app is running, shown as a local
///   notification.
/// Both use the same notification id and tag, so a duplicate silently
/// replaces the first one.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// FCM topic every phone subscribes to; send-push sends to it.
  static const pushTopic = 'annonces';

  static const _channel = AndroidNotificationChannel(
    'kaaduk_announcements',
    'Annonces',
    description: 'Nouveaux enseignements et rappels',
    importance: Importance.high,
  );

  static Future<void> init() async {
    if (!kIsWeb) {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      // Permission is requested later, by maybeAskOnFirstLaunch.
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) =>
            openLink(response.payload),
      );
      // The app was launched by tapping a notification.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        unawaited(openLink(launch!.notificationResponse?.payload));
      }

      // Pushes received while the app is closed are posted to this channel.
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);
      await _initPush();
    }

    SupabaseService.client
        .channel('public:notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) {
            final notification = AppNotification.fromMap(payload.newRecord);
            _show(notification);
          },
        )
        .subscribe();
  }

  /// Firebase Cloud Messaging, Android only for now (iPhone needs the Apple
  /// Developer account's push key). Never blocks startup: subscribing
  /// needs the network, and Firebase retries it by itself.
  static Future<void> _initPush() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp(options: firebaseAndroidOptions);
      final messaging = FirebaseMessaging.instance;
      unawaited(messaging.subscribeToTopic(pushTopic).catchError((Object e) {
        debugPrint('FCM subscribe failed: $e');
      }));
      // The system does not display pushes while the app is in foreground.
      FirebaseMessaging.onMessage.listen((message) {
        final notification = message.notification;
        final id = message.data['id'] as String?;
        if (notification == null || id == null) return;
        _showLocal(
          tag: id,
          title: notification.title ?? '',
          body: notification.body ?? '',
          link: message.data['link_url'] as String?,
        );
      });
      FirebaseMessaging.onMessageOpenedApp
          .listen((message) => openLink(message.data['link_url'] as String?));
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        unawaited(openLink(initial.data['link_url'] as String?));
      }
    } catch (e) {
      debugPrint('Push notifications unavailable: $e');
    }
  }

  /// Whether [url] points to the Play Store page.
  static bool isStoreLink(String? url) =>
      url != null && url.contains('play.google.com');

  /// On iPhone, store links are replaced with [AppConstants.appStoreUrl].
  static String? linkForThisPlatform(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    if (!kIsWeb && _isIOS && isStoreLink(url)) return AppConstants.appStoreUrl;
    return url;
  }

  /// Opens a notification link in an external app.
  static Future<void> openLink(String? url) async {
    url = linkForThisPlatform(url);
    if (url == null) return;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Could not open notification link: $e');
    }
  }

  static const _nativeChannel =
      MethodChannel('com.kaaduk.serignesaammbaye/notification');

  /// Install time of the app on Android, used to identify an installation.
  static Future<String> _installationId() async {
    if (_isIOS) return '';
    try {
      final ms = await _nativeChannel.invokeMethod<int>('firstInstallTime');
      return '${ms ?? ''}';
    } catch (_) {
      return '';
    }
  }

  /// Opens the system notification settings of the app.
  static Future<void> openSettings() async {
    if (kIsWeb) return;
    try {
      if (_isIOS) {
        await launchUrl(Uri.parse('app-settings:'));
      } else {
        await _nativeChannel.invokeMethod<void>('openNotificationSettings');
      }
    } catch (e) {
      debugPrint('Could not open notification settings: $e');
    }
  }

  /// Shows the system permission dialog once per installation.
  ///
  /// The prompt is tracked by install time rather than a plain flag because
  /// Android's auto-backup restores app data after a reinstall.
  static Future<void> maybeAskOnFirstLaunch() async {
    if (kIsWeb) return;
    final install = await _installationId();
    final askedFor = LocalStore.notificationPromptInstall();
    if (askedFor == null && LocalStore.notificationPromptCount() > 0) {
      // Already asked by an earlier version on this installation.
      await LocalStore.setNotificationPromptInstall(install);
      return;
    }
    if (askedFor != null && askedFor == install) return;
    await LocalStore.markNotificationPromptShown();
    await LocalStore.setNotificationPromptInstall(install);
    if (await areEnabled()) return;
    try {
      if (_isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      } else {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
    }
  }

  /// Whether notifications are currently allowed for the app.
  static Future<bool> areEnabled() async {
    if (kIsWeb) return false;
    if (_isIOS) {
      try {
        final options = await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.checkPermissions();
        return options?.isEnabled ?? true;
      } catch (_) {
        return true;
      }
    }
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.areNotificationsEnabled() ??
          true;
    } catch (_) {
      return true;
    }
  }

  /// Requests the permission and opens the notification settings when it
  /// is denied.
  static Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    if (_isIOS) return _requestIOSPermission();
    try {
      final granted = await _plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
      if (!granted) {
        await _nativeChannel.invokeMethod<void>('openNotificationSettings');
      }
      return granted;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      return false;
    }
  }

  static bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  /// iOS shows the dialog only once; after a refusal, open the settings.
  static Future<bool> _requestIOSPermission() async {
    try {
      final granted = await _plugin
              .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
      if (!granted) {
        await launchUrl(Uri.parse('app-settings:'));
      }
      return granted;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      return false;
    }
  }

  static Future<void> _show(AppNotification notification) => _showLocal(
        tag: notification.id,
        title: notification.title,
        body: notification.body,
        link: notification.linkUrl,
      );

  static Future<void> _showLocal({
    required String tag,
    required String title,
    required String body,
    String? link,
  }) async {
    if (kIsWeb) return;
    // Same id and tag as the push, so a duplicate replaces it silently.
    final androidDetails = AndroidNotificationDetails(
      _channel.id,
      _channel.name,
      channelDescription: _channel.description,
      importance: Importance.high,
      priority: Priority.high,
      tag: tag,
      onlyAlertOnce: true,
    );
    await _plugin.show(
      _isIOS ? tag.hashCode : 0,
      title,
      body,
      NotificationDetails(
        android: androidDetails,
        iOS: const DarwinNotificationDetails(),
      ),
      payload: link,
    );
  }

  static Future<List<AppNotification>> fetchAll() async {
    final rows = await SupabaseService.client
        .from('notifications')
        .select()
        .order('created_at', ascending: false);
    return rows.map((r) => AppNotification.fromMap(r)).toList();
  }

  static Future<void> send(
      {required String title, required String body, String? linkUrl}) async {
    final uid = SupabaseService.client.auth.currentUser?.id;
    await SupabaseService.client.from('notifications').insert({
      'title': title,
      'body': body,
      'link_url': linkUrl,
      'created_by': uid,
    });
  }

  static Future<void> delete(String id) =>
      SupabaseService.client.from('notifications').delete().eq('id', id);

  static DateTime? lastSeenAt() => LocalStore.notificationsLastSeenAt();

  static Future<void> markSeenNow() => LocalStore.markNotificationsSeenNow();
}
