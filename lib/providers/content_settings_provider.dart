import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/supabase_service.dart';

/// Admin-editable content of the contact, share and privacy policy screens.
///
/// autoDispose so that each visit fetches the latest version.

final contactEmailProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_email');
});

final contactPhoneProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_phone');
});

final contactLocationProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_location');
});

/// Optional image and link replacing the default icon and `mailto:` of the
/// email row.
final contactEmailImageProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_email_image');
});

final contactEmailLinkProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_email_link');
});

/// Optional image and text block linking to an admin-defined URL, such as
/// WhatsApp.
final contactQuickLinkImageProvider =
    FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_quick_link_image');
});

final contactQuickLinkUrlProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_quick_link_url');
});

final contactQuickLinkLabelProvider =
    FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('contact_quick_link_label');
});

final shareLinkProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('share_link');
});

final shareMessageProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('share_message');
});

final privacyPolicyTextProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('privacy_policy_text');
});

final donationCardTitleProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('donation_card_title');
});

final donationCardSubtitleProvider = FutureProvider.autoDispose<String?>((ref) {
  return SupabaseService.fetchSetting('donation_card_subtitle');
});
