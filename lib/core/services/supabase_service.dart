import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/error_messages.dart';

import '../../models/action_log.dart';
import '../../models/admin_profile.dart';
import '../../models/announcement.dart';
import '../../models/audio_teaching.dart';
import '../../models/category.dart';
import '../../models/quran_link.dart';
import '../../models/series.dart';
import '../../models/xassida.dart';
import '../constants.dart';

/// Typed access to the Supabase backend.
class SupabaseService {
  SupabaseService._();

  static final SupabaseClient client = Supabase.instance.client;

  /// For screens with an offline fallback: fails immediately without a
  /// network and after 10 s otherwise, since the Supabase client has no
  /// timeout of its own.
  static Future<T> _withOfflineGuard<T>(Future<T> Function() fetch) async {
    if (!kIsWeb) {
      final results = await Connectivity().checkConnectivity();
      if (results.every((r) => r == ConnectivityResult.none)) {
        throw const OfflineException();
      }
    }
    return fetch().timeout(const Duration(seconds: 10));
  }

  // ---- Public catalog (published-only for anonymous listeners) ----

  static Future<List<Category>> fetchCategories() async {
    final rows =
        await client.from('categories').select().order('name', ascending: true);
    return rows.map((r) => Category.fromMap(r)).toList();
  }

  static Future<List<AudioSeries>> fetchSeries({String? categoryId}) async {
    var query = client.from('series').select();
    if (categoryId != null) {
      query = query.eq('category_id', categoryId);
    }
    final rows = await query.order('name', ascending: true);
    return rows.map((r) => AudioSeries.fromMap(r)).toList();
  }

  /// `audio_categories(category_id)` embeds every category an audio
  /// belongs to (many-to-many) alongside its own columns.
  static const String _audioSelect = '*, audio_categories(category_id)';

  static Future<List<AudioTeaching>> fetchPublishedAudios() =>
      _withOfflineGuard(() async {
        final rows = await client
            .from('audios')
            .select(_audioSelect)
            .eq('status', AudioStatus.published)
            .order('created_at', ascending: false);
        return rows.map((r) => AudioTeaching.fromMap(r)).toList();
      });

  /// A published teaching by id, or null if it does not exist (anymore).
  static Future<AudioTeaching?> fetchPublishedAudio(String id) async {
    final row = await client
        .from('audios')
        .select(_audioSelect)
        .eq('id', id)
        .eq('status', AudioStatus.published)
        .maybeSingle();
    return row == null ? null : AudioTeaching.fromMap(row);
  }

  static Future<List<AudioTeaching>> fetchMostPlayedAudios(
      {int limit = 5}) async {
    final rows = await client
        .from('audios')
        .select(_audioSelect)
        .eq('status', AudioStatus.published)
        .order('play_count', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map((r) => AudioTeaching.fromMap(r)).toList();
  }

  /// Goes through a SECURITY DEFINER function, so anonymous users cannot
  /// write any other column of `audios`.
  static Future<void> incrementPlayCount(String audioId) async {
    await client.rpc('increment_play_count', params: {'audio_id': audioId});
  }

  static Future<List<AudioTeaching>> searchAudios({
    String? query,
    String? categoryId,
    int? maxDurationSeconds,
  }) async {
    // `!inner` filters the audios themselves, not just the embedded rows.
    var q = client
        .from('audios')
        .select(categoryId != null
            ? '*, audio_categories!inner(category_id)'
            : _audioSelect)
        .eq('status', AudioStatus.published);
    if (query != null && query.trim().isNotEmpty) {
      q = q.ilike('title', '%${query.trim()}%');
    }
    if (categoryId != null) {
      q = q.eq('audio_categories.category_id', categoryId);
    }
    if (maxDurationSeconds != null) {
      q = q.lte('duration_seconds', maxDurationSeconds);
    }
    final rows = await q.order('created_at', ascending: false);
    return rows.map((r) => AudioTeaching.fromMap(r)).toList();
  }

  // ---- Admin ----

  static Future<AdminProfile?> fetchAdminProfile(String userId) async {
    final row =
        await client.from('admins').select().eq('id', userId).maybeSingle();
    if (row == null) return null;
    return AdminProfile.fromMap(row);
  }

  static Future<List<AudioTeaching>> fetchAllAudiosForAdmin() async {
    final rows = await client
        .from('audios')
        .select(_audioSelect)
        .order('created_at', ascending: false);
    return rows.map((r) => AudioTeaching.fromMap(r)).toList();
  }

  static Future<void> _setAudioCategories(
      String audioId, List<String> categoryIds) async {
    await client.from('audio_categories').delete().eq('audio_id', audioId);
    if (categoryIds.isEmpty) return;
    await client.from('audio_categories').insert([
      for (final categoryId in categoryIds)
        {'audio_id': audioId, 'category_id': categoryId},
    ]);
  }

  static Future<AudioTeaching> createAudio(
    AudioTeaching audio, {
    List<String> categoryIds = const [],
  }) async {
    final row = await client
        .from('audios')
        .insert(audio.toInsertMap())
        .select()
        .single();
    final created = AudioTeaching.fromMap(row);
    await _setAudioCategories(created.id, categoryIds);
    return AudioTeaching.fromMap({
      ...row,
      'audio_categories': categoryIds.map((c) => {'category_id': c}).toList()
    });
  }

  static Future<AudioTeaching> updateAudio(
    String id,
    Map<String, dynamic> changes, {
    List<String>? categoryIds,
  }) async {
    final row = await client
        .from('audios')
        .update(changes)
        .eq('id', id)
        .select()
        .single();
    if (categoryIds != null) {
      await _setAudioCategories(id, categoryIds);
    }
    return AudioTeaching.fromMap({
      ...row,
      if (categoryIds != null)
        'audio_categories': categoryIds.map((c) => {'category_id': c}).toList(),
    });
  }

  static Future<void> hardDeleteAudio(String id) async {
    await client.from('audios').delete().eq('id', id);
  }

  static Future<Category> createCategory(Category category) async {
    final row = await client
        .from('categories')
        .insert(category.toMap())
        .select()
        .single();
    return Category.fromMap(row);
  }

  static Future<void> updateCategory(
      String id, Map<String, dynamic> changes) async {
    await client.from('categories').update(changes).eq('id', id);
  }

  /// Linked audios and series become uncategorized (`on delete set null`).
  static Future<void> deleteCategory(String id) async {
    await client.from('categories').delete().eq('id', id);
  }

  static Future<List<AdminProfile>> fetchAdmins() async {
    final rows = await client
        .from('admins')
        .select()
        .order('created_at', ascending: true);
    return rows.map((r) => AdminProfile.fromMap(r)).toList();
  }

  /// Grants the admin role to an existing Supabase Auth user. The user
  /// itself must be created from the Supabase dashboard.
  static Future<AdminProfile> createAdmin({
    required String userId,
    required String displayName,
    required String role,
  }) async {
    final row = await client
        .from('admins')
        .insert({'id': userId, 'display_name': displayName, 'role': role})
        .select()
        .single();
    return AdminProfile.fromMap(row);
  }

  static Future<void> setAdminActive(String id, bool active) async {
    await client.from('admins').update({'active': active}).eq('id', id);
  }

  static Future<List<ActionLog>> fetchActionLogs({int limit = 100}) async {
    final rows = await client
        .from('action_logs')
        .select()
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map((r) => ActionLog.fromMap(r)).toList();
  }

  static Future<void> logAction({
    required String action,
    required String targetType,
    String? targetId,
    String result = 'success',
  }) async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    await client.from('action_logs').insert({
      'admin_id': uid,
      'action': action,
      'target_type': targetType,
      'target_id': targetId,
      'result': result,
    });
  }

  static Future<String?> fetchSetting(String key) async {
    final row =
        await client.from('app_settings').select().eq('key', key).maybeSingle();
    if (row == null) return null;
    final value = row['value'];
    return value is String ? value : value?.toString();
  }

  /// `biography_series` is stored as a JSON string, like any other value.
  static Future<void> updateSetting(String key, dynamic value) async {
    await client.from('app_settings').upsert({'key': key, 'value': value});
  }

  // ---- Quran links ----

  static Future<List<QuranLink>> fetchQuranLinks({int? surah}) async {
    var q = client.from('quran_links').select();
    if (surah != null) {
      q = q.eq('surah', surah);
    }
    final rows = await q.order('ayah', ascending: true);
    return rows.map((r) => QuranLink.fromMap(r)).toList();
  }

  static Future<QuranLink> createQuranLink(QuranLink link) async {
    final row = await client
        .from('quran_links')
        .insert(link.toInsertMap())
        .select()
        .single();
    return QuranLink.fromMap(row);
  }

  static Future<void> deleteQuranLink(String id) async {
    await client.from('quran_links').delete().eq('id', id);
  }

  // ---- Xassida (PDF books) ----

  static Future<List<Xassida>> fetchXassidas() => _withOfflineGuard(() async {
        final rows = await client
            .from('xassidas')
            .select()
            .order('created_at', ascending: false);
        return rows.map((r) => Xassida.fromMap(r)).toList();
      });

  static Future<Xassida> createXassida(Xassida xassida) async {
    final row = await client
        .from('xassidas')
        .insert({
          ...xassida.toInsertMap(),
          'created_by': client.auth.currentUser?.id,
        })
        .select()
        .single();
    return Xassida.fromMap(row);
  }

  static Future<void> updateXassida(
      String id, Map<String, dynamic> changes) async {
    await client.from('xassidas').update(changes).eq('id', id);
  }

  static Future<void> deleteXassida(String id) async {
    await client.from('xassidas').delete().eq('id', id);
  }

  // ---- Announcements (Home screen carousel) ----

  static Future<List<Announcement>> fetchAnnouncements() async {
    final rows = await client
        .from('announcements')
        .select()
        .eq('is_active', true)
        .order('sort_order', ascending: true)
        .order('created_at', ascending: false);
    return rows.map((r) => Announcement.fromMap(r)).toList();
  }

  static Future<List<Announcement>> fetchAllAnnouncementsForAdmin() async {
    final rows = await client
        .from('announcements')
        .select()
        .order('sort_order', ascending: true)
        .order('created_at', ascending: false);
    return rows.map((r) => Announcement.fromMap(r)).toList();
  }

  static Future<Announcement> createAnnouncement(
      Announcement announcement) async {
    final row = await client
        .from('announcements')
        .insert({
          ...announcement.toInsertMap(),
          'created_by': client.auth.currentUser?.id,
        })
        .select()
        .single();
    return Announcement.fromMap(row);
  }

  static Future<void> updateAnnouncement(
      String id, Map<String, dynamic> changes) async {
    await client.from('announcements').update(changes).eq('id', id);
  }

  static Future<void> deleteAnnouncement(String id) async {
    await client.from('announcements').delete().eq('id', id);
  }

  // ---- Storage ----

  static Future<String> uploadAudioFile(String path, Uint8List bytes) async {
    await client.storage
        .from(AppConstants.audioBucket)
        .uploadBinary(path, bytes);
    return client.storage.from(AppConstants.audioBucket).getPublicUrl(path);
  }

  static Future<String> uploadImageFile(String path, Uint8List bytes) async {
    await client.storage
        .from(AppConstants.imagesBucket)
        .uploadBinary(path, bytes);
    return client.storage.from(AppConstants.imagesBucket).getPublicUrl(path);
  }

  static Future<String> uploadDocumentFile(String path, Uint8List bytes) async {
    await client.storage.from(AppConstants.documentsBucket).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'application/pdf'),
        );
    return client.storage.from(AppConstants.documentsBucket).getPublicUrl(path);
  }
}
