import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Media notification color, following the app theme ([AppTheme.accentOf]).
/// It must stay bright: Samsung One UI hides the controls on a dark color.
///
/// audio_service only reads the color at init, so changes go through a
/// method channel in MainActivity.kt.
class NotificationColor {
  NotificationColor._();

  static const _channel =
      MethodChannel('com.kaaduk.serignesaammbaye/notification');

  static Color forMode(ThemeMode mode) =>
      mode == ThemeMode.dark ? AppTheme.mintAccent : AppTheme.secondary;

  static Future<void> apply(ThemeMode mode) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setColor', forMode(mode).toARGB32());
    } catch (e) {
      // Cosmetic: never let it break the theme switch.
      debugPrint('Notification color update failed: $e');
    }
  }
}
