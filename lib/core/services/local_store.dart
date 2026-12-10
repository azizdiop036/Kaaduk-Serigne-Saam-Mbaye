import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import 'quran_service.dart';

/// Per-device storage for listeners, who have no account: favorites,
/// history, downloads, Tasbih counts, Quran bookmarks and settings.
class LocalStore {
  LocalStore._();

  static const String favoritesBox = 'favorites';
  static const String historyBox = 'history';
  static const String downloadsBox = 'downloads';
  static const String settingsBox = 'settings';
  static const String tasbihDailyBox = 'tasbih_daily';
  static const String tasbihSessionsBox = 'tasbih_sessions';
  static const String quranBookmarksBox = 'quran_bookmarks';
  static const String xassidaDownloadsBox = 'xassida_downloads';
  static const String xassidaPinsBox = 'xassida_pins';
  static const String playCountedBox = 'play_counted';

  static late Box<Map> favorites;
  static late Box<Map> history;
  static late Box<Map> downloads;
  static late Box<dynamic> settings;
  static late Box<int> tasbihDaily;
  static late Box<Map> tasbihSessions;
  static late Box<Map> quranBookmarks;
  static late Box<Map> xassidaDownloads;
  static late Box<int> xassidaPins;
  static late Box<bool> playCounted;

  static final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');

  static Future<void> init() async {
    favorites = await Hive.openBox<Map>(favoritesBox);
    history = await Hive.openBox<Map>(historyBox);
    downloads = await Hive.openBox<Map>(downloadsBox);
    settings = await Hive.openBox<dynamic>(settingsBox);
    tasbihDaily = await Hive.openBox<int>(tasbihDailyBox);
    tasbihSessions = await Hive.openBox<Map>(tasbihSessionsBox);
    quranBookmarks = await Hive.openBox<Map>(quranBookmarksBox);
    xassidaDownloads = await Hive.openBox<Map>(xassidaDownloadsBox);
    xassidaPins = await Hive.openBox<int>(xassidaPinsBox);
    playCounted = await Hive.openBox<bool>(playCountedBox);
    // Obsolete key from older versions.
    unawaited(settings.delete('quran_mushaf_view'));
  }

  // ---- Play count (first listen per device only) ----

  static bool hasCountedPlay(String audioId) =>
      playCounted.containsKey(audioId);

  static Future<void> markPlayCounted(String audioId) =>
      playCounted.put(audioId, true);

  // ---- Favorites ----

  static bool isFavorite(String audioId) => favorites.containsKey(audioId);

  static Future<void> toggleFavorite(String audioId) async {
    if (favorites.containsKey(audioId)) {
      await favorites.delete(audioId);
    } else {
      await favorites.put(audioId, {
        'audioId': audioId,
        'addedAt': DateTime.now().toIso8601String(),
      });
    }
  }

  static List<String> favoriteIds() => favorites.keys.cast<String>().toList();

  // ---- History ----

  static Future<void> recordProgress(String audioId, Duration position) async {
    await history.put(audioId, {
      'audioId': audioId,
      'positionMs': position.inMilliseconds,
      'lastPlayedAt': DateTime.now().toIso8601String(),
    });
  }

  static Duration lastPosition(String audioId) {
    final entry = history.get(audioId);
    if (entry == null) return Duration.zero;
    return Duration(milliseconds: entry['positionMs'] as int? ?? 0);
  }

  static List<Map> recentHistory({int limit = 20}) {
    final entries = history.values.toList()
      ..sort((a, b) =>
          (b['lastPlayedAt'] as String).compareTo(a['lastPlayedAt'] as String));
    return entries.take(limit).toList();
  }

  // ---- Downloads ----

  static Future<void> saveDownload({
    required String audioId,
    required String localPath,
    required int fileSizeBytes,
    required String title,
    required String audioUrl,
    required int durationSeconds,
    String? imageUrl,
    List<String> categoryIds = const [],
  }) async {
    await downloads.put(audioId, {
      'audioId': audioId,
      'localPath': localPath,
      'fileSizeBytes': fileSizeBytes,
      'downloadedAt': DateTime.now().toIso8601String(),
      // Duplicated from the audio's own record so a downloaded teaching can
      // be listed and played entirely offline, with no server round trip.
      'title': title,
      'audioUrl': audioUrl,
      'durationSeconds': durationSeconds,
      'imageUrl': imageUrl,
      'categoryIds': categoryIds,
    });
  }

  static Future<void> removeDownload(String audioId) async {
    await downloads.delete(audioId);
  }

  static Map? downloadFor(String audioId) => downloads.get(audioId);

  static bool isDownloaded(String audioId) => downloads.containsKey(audioId);

  static int totalDownloadedBytes() {
    return downloads.values.fold<int>(
      0,
      (sum, entry) => sum + (entry['fileSizeBytes'] as int? ?? 0),
    );
  }

  static List<Map> allDownloads() => downloads.values.toList();

  // ---- Xassida downloads ----

  static Future<void> saveXassidaDownload({
    required String xassidaId,
    required String localPath,
    required int fileSizeBytes,
    required String title,
  }) async {
    await xassidaDownloads.put(xassidaId, {
      'xassidaId': xassidaId,
      'localPath': localPath,
      'fileSizeBytes': fileSizeBytes,
      'title': title,
      'downloadedAt': DateTime.now().toIso8601String(),
    });
  }

  static Future<void> removeXassidaDownload(String xassidaId) async {
    await xassidaDownloads.delete(xassidaId);
  }

  static Map? xassidaDownloadFor(String xassidaId) =>
      xassidaDownloads.get(xassidaId);

  static bool isXassidaDownloaded(String xassidaId) =>
      xassidaDownloads.containsKey(xassidaId);

  static List<Map> allXassidaDownloads() => xassidaDownloads.values.toList();

  // ---- Xassida pins (favorites) ----

  static bool isXassidaPinned(String xassidaId) =>
      xassidaPins.containsKey(xassidaId);

  static Future<void> toggleXassidaPin(String xassidaId) {
    if (xassidaPins.containsKey(xassidaId)) {
      return xassidaPins.delete(xassidaId);
    }
    return xassidaPins.put(xassidaId, DateTime.now().millisecondsSinceEpoch);
  }

  /// Lower values were pinned earlier; used to order pinned items.
  static int? xassidaPinOrder(String xassidaId) => xassidaPins.get(xassidaId);

  // ---- Admin login lockout ----
  //
  // Per device: after 5 failed attempts the lockout doubles each time
  // (1, 2, 4... minutes, up to 30).

  static int adminLoginFailCount() =>
      settings.get('admin_login_fail_count') as int? ?? 0;

  static Future<void> setAdminLoginFailCount(int count) =>
      settings.put('admin_login_fail_count', count);

  static int adminLoginLockoutLevel() =>
      settings.get('admin_login_lockout_level') as int? ?? 0;

  static Future<void> setAdminLoginLockoutLevel(int level) =>
      settings.put('admin_login_lockout_level', level);

  static DateTime? adminLoginLockoutUntil() {
    final iso = settings.get('admin_login_lockout_until') as String?;
    return iso == null ? null : DateTime.tryParse(iso);
  }

  static Future<void> setAdminLoginLockoutUntil(DateTime? until) =>
      settings.put('admin_login_lockout_until', until?.toIso8601String());

  static Future<void> clearAdminLoginThrottle() async {
    await setAdminLoginFailCount(0);
    await setAdminLoginLockoutLevel(0);
    await setAdminLoginLockoutUntil(null);
  }

  // ---- Appearance ----

  static ThemeMode themeMode() {
    final value = settings.get('theme_mode') as String?;
    // Dark by default; only an explicit choice of the light theme keeps it.
    return value == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  static Future<void> setThemeMode(ThemeMode mode) =>
      settings.put('theme_mode', mode == ThemeMode.dark ? 'dark' : 'light');

  // ---- Notifications ----

  static DateTime? notificationsLastSeenAt() {
    final iso = settings.get('notifications_last_seen') as String?;
    return iso == null ? null : DateTime.parse(iso);
  }

  static Future<void> markNotificationsSeenNow() =>
      settings.put('notifications_last_seen', DateTime.now().toIso8601String());

  // ---- Xassida reader ----

  /// Last page read (0-based) in a Xassida PDF, keyed by its local file.
  static int xassidaLastPage(String filePath) =>
      settings.get('xassida_last_page:$filePath') as int? ?? 0;

  static Future<void> setXassidaLastPage(String filePath, int page) =>
      settings.put('xassida_last_page:$filePath', page);

  static bool pdfNightMode() =>
      settings.get('pdf_night_mode') as bool? ?? false;

  static Future<void> setPdfNightMode(bool enabled) =>
      settings.put('pdf_night_mode', enabled);

  /// Notifications older than this are hidden, so a new install does not
  /// show past announcements.
  static DateTime notificationsVisibleSince() {
    final iso = settings.get('notifications_visible_since') as String?;
    return iso == null
        ? DateTime.fromMillisecondsSinceEpoch(0)
        : DateTime.parse(iso);
  }

  /// Called at startup: new installs start their feed now, existing users
  /// keep their history.
  static Future<void> ensureNotificationsVisibleSince() async {
    if (settings.get('notifications_visible_since') != null) return;
    final existingUser = settings.get('notifications_last_seen') != null;
    final since =
        existingUser ? DateTime.fromMillisecondsSinceEpoch(0) : DateTime.now();
    await settings.put(
        'notifications_visible_since', since.toUtc().toIso8601String());
  }

  /// Number of permission prompts shown. The legacy boolean counts as 1.
  static int notificationPromptCount() {
    final count = settings.get('notification_prompt_count') as int?;
    if (count != null) return count;
    return (settings.get('notification_prompt_shown') as bool? ?? false)
        ? 1
        : 0;
  }

  /// Time of the last permission prompt, if recorded.
  static DateTime? notificationPromptLastShownAt() {
    final ms = settings.get('notification_prompt_last_shown_at') as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Installation on which the permission was last requested.
  static String? notificationPromptInstall() =>
      settings.get('notification_prompt_install') as String?;

  static Future<void> setNotificationPromptInstall(String install) =>
      settings.put('notification_prompt_install', install);

  static Future<void> markNotificationPromptShown() async {
    await settings.put(
        'notification_prompt_count', notificationPromptCount() + 1);
    await settings.put(
      'notification_prompt_last_shown_at',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  // ---- Tasbih ----

  /// Shown (and archived) until the listener picks another dhikr. Must stay
  /// the first entry of `dhikrPresets`.
  static const String defaultDhikr = 'سبحان الله';

  static String currentDhikr() =>
      settings.get('tasbih_current_dhikr') as String? ?? defaultDhikr;

  static Future<void> setCurrentDhikr(String dhikr) =>
      settings.put('tasbih_current_dhikr', dhikr);

  /// Latin transcription the listener typed for a custom dhikr (presets
  /// have theirs built in), keyed by the Arabic text; null if none.
  static String? customDhikrTranscription(String dhikr) =>
      (settings.get('tasbih_custom_transcriptions') as Map?)?[dhikr] as String?;

  static Future<void> setCustomDhikrTranscription(
      String dhikr, String? transcription) {
    final all = Map<String, String>.from(
        settings.get('tasbih_custom_transcriptions') as Map? ?? const {});
    if (transcription == null || transcription.isEmpty) {
      all.remove(dhikr);
    } else {
      all[dhikr] = transcription;
    }
    return settings.put('tasbih_custom_transcriptions', all);
  }

  static int currentGoal() => settings.get('tasbih_current_goal') as int? ?? 33;

  static Future<void> setCurrentGoal(int goal) =>
      settings.put('tasbih_current_goal', goal);

  static bool tasbihSoundEnabled() =>
      settings.get('tasbih_sound_enabled') as bool? ?? true;

  static Future<void> setTasbihSoundEnabled(bool enabled) =>
      settings.put('tasbih_sound_enabled', enabled);

  static bool tasbihVibrationEnabled() =>
      settings.get('tasbih_vibration_enabled') as bool? ?? true;

  static Future<void> setTasbihVibrationEnabled(bool enabled) =>
      settings.put('tasbih_vibration_enabled', enabled);

  /// Archives the previous day's count into the history when the day
  /// changes, so a session spanning midnight is not lost.
  ///
  /// Safe to call without awaiting: Hive updates its in-memory state
  /// synchronously.
  static void _carryOverIfNewDay() {
    final todayKey = _dayFormat.format(DateTime.now());
    final lastKey = settings.get('tasbih_last_day_key') as String?;
    if (lastKey == todayKey) return;
    if (lastKey != null) {
      final staleCount = tasbihDaily.get(lastKey, defaultValue: 0) ?? 0;
      if (staleCount > 0) _archiveTasbihSession(staleCount);
      unawaited(tasbihDaily.delete(lastKey));
    }
    unawaited(settings.put('tasbih_last_day_key', todayKey));
  }

  static int tasbihCountForToday() {
    _carryOverIfNewDay();
    final key = _dayFormat.format(DateTime.now());
    return tasbihDaily.get(key, defaultValue: 0) ?? 0;
  }

  static Future<int> incrementTasbih() async {
    _carryOverIfNewDay();
    final key = _dayFormat.format(DateTime.now());
    final next = (tasbihDaily.get(key, defaultValue: 0) ?? 0) + 1;
    await tasbihDaily.put(key, next);
    return next;
  }

  static Future<int> undoTasbih() async {
    _carryOverIfNewDay();
    final key = _dayFormat.format(DateTime.now());
    final current = tasbihDaily.get(key, defaultValue: 0) ?? 0;
    final next = current > 0 ? current - 1 : 0;
    await tasbihDaily.put(key, next);
    return next;
  }

  static Future<void> resetTasbihToday() async {
    _carryOverIfNewDay();
    final key = _dayFormat.format(DateTime.now());
    final current = tasbihDaily.get(key, defaultValue: 0) ?? 0;
    if (current > 0) {
      _archiveTasbihSession(current);
    }
    await tasbihDaily.put(key, 0);
  }

  static void _archiveTasbihSession(int count) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    unawaited(tasbihSessions.put(id, {
      'dhikr': currentDhikr(),
      'goal': currentGoal(),
      'count': count,
      'endedAt': DateTime.now().toIso8601String(),
    }));
  }

  static List<Map> tasbihSessionHistory({int limit = 30}) {
    final entries = tasbihSessions.values.toList()
      ..sort(
          (a, b) => (b['endedAt'] as String).compareTo(a['endedAt'] as String));
    return entries.take(limit).toList();
  }

  // ---- Quran bookmarks ----

  // Warsh numbers verses differently, so its bookmarks use their own keys.
  static String _quranKey(int surah, int ayah, QuranRiwaya riwaya) =>
      riwaya == QuranRiwaya.warsh ? 'w_${surah}_$ayah' : '${surah}_$ayah';

  static bool isQuranBookmarked(int surah, int ayah, QuranRiwaya riwaya) =>
      quranBookmarks.containsKey(_quranKey(surah, ayah, riwaya));

  static Future<void> toggleQuranBookmark(
      int surah, int ayah, QuranRiwaya riwaya) async {
    final key = _quranKey(surah, ayah, riwaya);
    if (quranBookmarks.containsKey(key)) {
      await quranBookmarks.delete(key);
    } else {
      await quranBookmarks.put(key, {
        'surah': surah,
        'ayah': ayah,
        'riwaya': riwaya.name,
        'addedAt': DateTime.now().toIso8601String(),
      });
    }
  }

  static List<Map> allQuranBookmarks() => quranBookmarks.values.toList();

  static QuranRiwaya quranRiwaya() => settings.get('quran_riwaya') == 'warsh'
      ? QuranRiwaya.warsh
      : QuranRiwaya.hafs;

  static Future<void> setQuranRiwaya(QuranRiwaya riwaya) =>
      settings.put('quran_riwaya', riwaya.name);

  /// Light/dark choice made on the surah reading page only; null follows
  /// the app's theme.
  static Brightness? quranPageBrightness() =>
      switch (settings.get('quran_page_theme')) {
        'light' => Brightness.light,
        'dark' => Brightness.dark,
        _ => null,
      };

  static Future<void> setQuranPageBrightness(Brightness brightness) =>
      settings.put('quran_page_theme', brightness.name);
}
