-- Kaaduk Serigne Saam Mbaye — Version 5 fix: expand the public-readable
-- app_settings keys.
--
-- Contact, share, privacy policy, donation-card text, and most of the
-- biography detail fields were added as admin-editable settings over the
-- course of development, but the public read policy on app_settings was
-- never updated to whitelist their keys. Listeners read as the `anon`
-- role, not as the admin — so RLS silently filtered these rows out of
-- every SELECT (no error, just an empty result), and the app always fell
-- back to its hardcoded defaults no matter what an admin saved. Only
-- wave_link, donations_enabled, and biography_text happened to already be
-- whitelisted, which is why those three worked and the rest didn't.
--
-- Run this in the same Supabase project's SQL editor, after schema.sql
-- through schema_v4.sql.

drop policy if exists "settings_public_read" on app_settings;
create policy "settings_public_read" on app_settings for select
  using (
    key in (
      'wave_link', 'donations_enabled',
      'biography_text', 'biography_subtitle', 'biography_teachings_label',
      'biography_series_label', 'biography_chronology', 'biography_photo_archives_count',
      'contact_email', 'contact_phone', 'contact_location',
      'share_link', 'share_message',
      'privacy_policy_text',
      'donation_card_title', 'donation_card_subtitle'
    )
    or is_principal(auth.uid())
  );
