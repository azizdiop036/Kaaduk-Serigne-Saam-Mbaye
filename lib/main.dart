import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/services/audio_player_service.dart';
import 'core/services/local_store.dart';
import 'core/services/notification_color.dart';
import 'core/services/notification_service.dart';
import 'core/services/quran_audio_downloads.dart';
import 'core/services/quran_service.dart';

void main() {
  // Catches errors raised outside the awaited startup calls, so that a
  // failing plugin never leaves the app on a blank screen.
  runZonedGuarded(_main, (error, stack) {
    // Native audio load failures are only reported here.
    if (AudioPlayerService.instance.handleNativePlaybackError(error)) {
      debugPrint('Audio load failed, retrying the same track: $error');
      return;
    }
    debugPrint('Uncaught zone error: $error\n$stack');
  });
}

Future<void> _main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    usePathUrlStrategy();
  }

  // Edge-to-edge on all Android versions, not only 15+. Scrollable content
  // adds the navigation bar height through withBottomInset.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  // Not ".env": static hosts such as Cloudflare Pages do not serve dotfiles.
  await dotenv.load(fileName: 'app.env');

  await Hive.initFlutter();
  await LocalStore.init();
  // A fresh install only shows notifications sent from now on.
  await LocalStore.ensureNotificationsVisibleSince();
  await QuranService.init();
  await QuranAudioDownloads.init();

  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.kaaduk.ssm.audio',
      androidNotificationChannelName: 'Kaddug Seriñ Saam Mbay',
      androidNotificationOngoing: true,
      // Must be set and bright enough: Samsung One UI hides the media
      // controls when this color is missing or dark. Theme changes are
      // applied later by NotificationColor.apply.
      //
      // Keep the default small icon: a custom androidNotificationIcon made
      // playback crash with "Invalid notification (no valid small icon)".
      notificationColor: NotificationColor.forMode(LocalStore.themeMode()),
    );
  } catch (e, st) {
    // The app still works without lock-screen and notification controls.
    debugPrint(
        'JustAudioBackground.init failed, continuing without it: $e\n$st');
  }

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  await NotificationService.init();

  runApp(const ProviderScope(child: KaadukApp()));
}
