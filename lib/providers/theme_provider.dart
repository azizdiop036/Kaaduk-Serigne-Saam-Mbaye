import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/local_store.dart';
import '../core/services/notification_color.dart';

/// App-wide light/dark mode, persisted on-device so the choice survives
/// an app restart.
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(LocalStore.themeMode());

  Future<void> toggle() => setDark(state != ThemeMode.dark);

  Future<void> setDark(bool dark) async {
    final next = dark ? ThemeMode.dark : ThemeMode.light;
    state = next;
    await LocalStore.setThemeMode(next);
    await NotificationColor.apply(next);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) => ThemeModeController(),
);
