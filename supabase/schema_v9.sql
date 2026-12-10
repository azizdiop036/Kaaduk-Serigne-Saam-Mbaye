-- Kaddug Seriñ Saam Mbay — Version 9: whitelist the biography "séries"
-- app_settings key for public read.
--
-- Same class of bug as schema_v5.sql / schema_v7.sql: the new
-- `biography_series` key (the biography split into chapters, edited in
-- Admin → Paramètres → Biographie) was added without being added to the
-- public-read whitelist. The admin's save succeeded, but listeners read
-- as the `anon` role, so RLS silently filtered the row out and the app
-- showed no séries — no error, just nothing.
--
-- Run this in the same Supabase project's SQL editor, after schema.sql
-- through schema_v8.sql. Safe to re-run.

drop policy if exists "settings_public_read" on app_settings;
create policy "settings_public_read" on app_settings for select
  using (
    key in (
      'wave_link', 'donations_enabled',
      'biography_text', 'biography_subtitle', 'biography_teachings_label',
      'biography_series_label', 'biography_chronology', 'biography_photo_archives_count',
      'biography_series',
      'contact_email', 'contact_phone', 'contact_location',
      'contact_quick_link_image', 'contact_quick_link_url', 'contact_quick_link_label',
      'contact_email_image', 'contact_email_link',
      'share_link', 'share_message',
      'privacy_policy_text',
      'donation_card_title', 'donation_card_subtitle'
    )
    or is_principal(auth.uid())
  );
