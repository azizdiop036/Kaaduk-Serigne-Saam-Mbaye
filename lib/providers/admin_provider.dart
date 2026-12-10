import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/services/supabase_service.dart';
import '../models/action_log.dart';
import '../models/admin_profile.dart';
import '../models/announcement.dart';
import '../models/audio_teaching.dart';
import '../models/category.dart';
import '../models/quran_link.dart';
import '../models/xassida.dart';
import 'biography_provider.dart';
import 'content_settings_provider.dart';
import 'library_provider.dart';
import 'xassidas_provider.dart';

final quranLinksProvider = FutureProvider<List<QuranLink>>((ref) {
  return SupabaseService.fetchQuranLinks();
});

final allAnnouncementsForAdminProvider =
    FutureProvider<List<Announcement>>((ref) {
  return SupabaseService.fetchAllAnnouncementsForAdmin();
});

final allAudiosForAdminProvider = FutureProvider<List<AudioTeaching>>((ref) {
  return SupabaseService.fetchAllAudiosForAdmin();
});

final adminsListProvider = FutureProvider<List<AdminProfile>>((ref) {
  return SupabaseService.fetchAdmins();
});

final actionLogsProvider = FutureProvider<List<ActionLog>>((ref) {
  return SupabaseService.fetchActionLogs();
});

final waveLinkSettingProvider = FutureProvider<String?>((ref) {
  return SupabaseService.fetchSetting('wave_link');
});

final donationsEnabledSettingProvider = FutureProvider<String?>((ref) {
  return SupabaseService.fetchSetting('donations_enabled');
});

class AdminController {
  AdminController(this._ref);
  final Ref _ref;

  Future<void> createAudio(AudioTeaching audio,
      {List<String> categoryIds = const []}) async {
    final created =
        await SupabaseService.createAudio(audio, categoryIds: categoryIds);
    await SupabaseService.logAction(
      action: 'create_audio',
      targetType: 'audio',
      targetId: created.id,
    );
    _refreshAudioLists();
  }

  Future<void> updateAudio(
    String id,
    Map<String, dynamic> changes, {
    List<String>? categoryIds,
  }) async {
    await SupabaseService.updateAudio(id, changes, categoryIds: categoryIds);
    await SupabaseService.logAction(
      action: 'update_audio',
      targetType: 'audio',
      targetId: id,
    );
    _refreshAudioLists();
  }

  Future<void> publish(String id) =>
      updateAudio(id, {'status': AudioStatus.published});

  Future<void> moveToTrash(String id) => updateAudio(id, {
        'status': AudioStatus.trash,
        'deleted_at': DateTime.now().toIso8601String(),
      });

  Future<void> restore(String id) => updateAudio(id, {
        'status': AudioStatus.draft,
        'deleted_at': null,
      });

  /// Restricted to the principal admin by RLS.
  Future<void> hardDelete(String id) async {
    await SupabaseService.hardDeleteAudio(id);
    await SupabaseService.logAction(
      action: 'hard_delete_audio',
      targetType: 'audio',
      targetId: id,
    );
    _refreshAudioLists();
  }

  Future<void> createCategory(Category category) async {
    await SupabaseService.createCategory(category);
    await SupabaseService.logAction(
      action: 'create_category',
      targetType: 'category',
      targetId: category.slug,
    );
    _ref.invalidate(categoriesProvider);
  }

  Future<void> updateCategory(String id, Map<String, dynamic> changes) async {
    await SupabaseService.updateCategory(id, changes);
    await SupabaseService.logAction(
      action: 'update_category',
      targetType: 'category',
      targetId: id,
    );
    _ref.invalidate(categoriesProvider);
  }

  Future<void> deleteCategory(String id) async {
    await SupabaseService.deleteCategory(id);
    await SupabaseService.logAction(
      action: 'delete_category',
      targetType: 'category',
      targetId: id,
    );
    _ref.invalidate(categoriesProvider);
  }

  Future<void> createAdmin({
    required String userId,
    required String displayName,
    required String role,
  }) async {
    await SupabaseService.createAdmin(
      userId: userId,
      displayName: displayName,
      role: role,
    );
    await SupabaseService.logAction(
      action: 'create_admin',
      targetType: 'admin',
      targetId: userId,
    );
    _ref.invalidate(adminsListProvider);
  }

  Future<void> setAdminActive(String id, bool active) async {
    await SupabaseService.setAdminActive(id, active);
    await SupabaseService.logAction(
      action: active ? 'activate_admin' : 'deactivate_admin',
      targetType: 'admin',
      targetId: id,
    );
    _ref.invalidate(adminsListProvider);
  }

  Future<void> updateWaveLink(String link) async {
    await SupabaseService.updateSetting('wave_link', link);
    await SupabaseService.logAction(
      action: 'update_wave_link',
      targetType: 'app_settings',
      targetId: 'wave_link',
    );
    _ref.invalidate(waveLinkSettingProvider);
  }

  Future<void> setDonationsEnabled(bool enabled) async {
    await SupabaseService.updateSetting('donations_enabled', enabled);
    await SupabaseService.logAction(
      action: 'toggle_donations',
      targetType: 'app_settings',
      targetId: 'donations_enabled',
    );
    _ref.invalidate(donationsEnabledSettingProvider);
  }

  Future<void> updateDonationCardText(
      {required String title, required String subtitle}) async {
    await SupabaseService.updateSetting('donation_card_title', title);
    await SupabaseService.updateSetting('donation_card_subtitle', subtitle);
    await SupabaseService.logAction(
      action: 'update_donation_card_text',
      targetType: 'app_settings',
      targetId: 'donation_card_text',
    );
    _ref.invalidate(donationCardTitleProvider);
    _ref.invalidate(donationCardSubtitleProvider);
  }

  Future<void> updateBiography({
    required String subtitle,
    required String teachingsLabel,
    required String seriesLabel,
    required String text,
    required String chronology,
  }) async {
    // `biography_series` and `biography_photo_archives_count` are left
    // unchanged.
    await SupabaseService.updateSetting('biography_subtitle', subtitle);
    await SupabaseService.updateSetting(
        'biography_teachings_label', teachingsLabel);
    await SupabaseService.updateSetting('biography_series_label', seriesLabel);
    await SupabaseService.updateSetting('biography_text', text);
    await SupabaseService.updateSetting('biography_chronology', chronology);
    await SupabaseService.logAction(
      action: 'update_biography',
      targetType: 'app_settings',
      targetId: 'biography',
    );
    _ref.invalidate(biographyTextProvider);
    _ref.invalidate(biographySubtitleProvider);
    _ref.invalidate(biographyTeachingsLabelProvider);
    _ref.invalidate(biographySeriesLabelProvider);
    _ref.invalidate(biographyChronologyProvider);
  }

  Future<void> updateContactInfo({
    required String email,
    required String phone,
    required String location,
  }) async {
    await SupabaseService.updateSetting('contact_email', email);
    await SupabaseService.updateSetting('contact_phone', phone);
    await SupabaseService.updateSetting('contact_location', location);
    await SupabaseService.logAction(
      action: 'update_contact_info',
      targetType: 'app_settings',
      targetId: 'contact',
    );
    _ref.invalidate(contactEmailProvider);
    _ref.invalidate(contactPhoneProvider);
    _ref.invalidate(contactLocationProvider);
  }

  Future<void> updateContactEmailLink({
    required String imageUrl,
    required String linkUrl,
  }) async {
    await SupabaseService.updateSetting('contact_email_image', imageUrl);
    await SupabaseService.updateSetting('contact_email_link', linkUrl);
    await SupabaseService.logAction(
      action: 'update_contact_email_link',
      targetType: 'app_settings',
      targetId: 'contact_email_link',
    );
    _ref.invalidate(contactEmailImageProvider);
    _ref.invalidate(contactEmailLinkProvider);
  }

  Future<void> updateContactQuickLink({
    required String imageUrl,
    required String linkUrl,
    required String label,
  }) async {
    await SupabaseService.updateSetting('contact_quick_link_image', imageUrl);
    await SupabaseService.updateSetting('contact_quick_link_url', linkUrl);
    await SupabaseService.updateSetting('contact_quick_link_label', label);
    await SupabaseService.logAction(
      action: 'update_contact_quick_link',
      targetType: 'app_settings',
      targetId: 'contact_quick_link',
    );
    _ref.invalidate(contactQuickLinkImageProvider);
    _ref.invalidate(contactQuickLinkUrlProvider);
    _ref.invalidate(contactQuickLinkLabelProvider);
  }

  Future<void> updateShareSettings({
    required String link,
    required String message,
  }) async {
    await SupabaseService.updateSetting('share_link', link);
    await SupabaseService.updateSetting('share_message', message);
    await SupabaseService.logAction(
      action: 'update_share_settings',
      targetType: 'app_settings',
      targetId: 'share',
    );
    _ref.invalidate(shareLinkProvider);
    _ref.invalidate(shareMessageProvider);
  }

  Future<void> updatePrivacyPolicy(String text) async {
    await SupabaseService.updateSetting('privacy_policy_text', text);
    await SupabaseService.logAction(
      action: 'update_privacy_policy',
      targetType: 'app_settings',
      targetId: 'privacy_policy_text',
    );
    _ref.invalidate(privacyPolicyTextProvider);
  }

  Future<void> createQuranLink(QuranLink link) async {
    final created = await SupabaseService.createQuranLink(link);
    await SupabaseService.logAction(
      action: 'create_quran_link',
      targetType: 'quran_link',
      targetId: created.id,
    );
    _ref.invalidate(quranLinksProvider);
  }

  Future<void> deleteQuranLink(String id) async {
    await SupabaseService.deleteQuranLink(id);
    await SupabaseService.logAction(
      action: 'delete_quran_link',
      targetType: 'quran_link',
      targetId: id,
    );
    _ref.invalidate(quranLinksProvider);
  }

  Future<void> createXassida(Xassida xassida) async {
    final created = await SupabaseService.createXassida(xassida);
    await SupabaseService.logAction(
      action: 'create_xassida',
      targetType: 'xassida',
      targetId: created.id,
    );
    _ref.invalidate(xassidasProvider);
  }

  Future<void> updateXassida(String id, Map<String, dynamic> changes) async {
    await SupabaseService.updateXassida(id, changes);
    await SupabaseService.logAction(
      action: 'update_xassida',
      targetType: 'xassida',
      targetId: id,
    );
    _ref.invalidate(xassidasProvider);
  }

  Future<void> deleteXassida(String id) async {
    await SupabaseService.deleteXassida(id);
    await SupabaseService.logAction(
      action: 'delete_xassida',
      targetType: 'xassida',
      targetId: id,
    );
    _ref.invalidate(xassidasProvider);
  }

  Future<void> createAnnouncement(Announcement announcement) async {
    final created = await SupabaseService.createAnnouncement(announcement);
    await SupabaseService.logAction(
      action: 'create_announcement',
      targetType: 'announcement',
      targetId: created.id,
    );
    _refreshAnnouncements();
  }

  Future<void> updateAnnouncement(
      String id, Map<String, dynamic> changes) async {
    await SupabaseService.updateAnnouncement(id, changes);
    await SupabaseService.logAction(
      action: 'update_announcement',
      targetType: 'announcement',
      targetId: id,
    );
    _refreshAnnouncements();
  }

  Future<void> deleteAnnouncement(String id) async {
    await SupabaseService.deleteAnnouncement(id);
    await SupabaseService.logAction(
      action: 'delete_announcement',
      targetType: 'announcement',
      targetId: id,
    );
    _refreshAnnouncements();
  }

  void _refreshAnnouncements() {
    _ref.invalidate(allAnnouncementsForAdminProvider);
    _ref.invalidate(announcementsProvider);
  }

  void _refreshAudioLists() {
    _ref.invalidate(allAudiosForAdminProvider);
    _ref.invalidate(publishedAudiosProvider);
  }
}

final adminControllerProvider = Provider((ref) => AdminController(ref));
