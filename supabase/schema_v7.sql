-- Kaaduk Serigne Saam Mbaye — Version 7 fix: whitelist the new Contact
-- quick-link / email-customization app_settings keys for public read.
--
-- Same class of bug as schema_v5.sql: these keys were added this session
-- (WhatsApp quick-link block + custom email icon/link on "Nous contacter")
-- but never added to the public-read whitelist. The admin's writes were
-- succeeding the whole time — RLS was just silently filtering the rows
-- out of every SELECT made as the `anon` role (listeners, and this app's
-- own verification queries), so the app kept looking like nothing had
-- been saved no matter how many times it was re-entered.
--
-- Run this in the same Supabase project's SQL editor, after schema.sql
-- through schema_v6.sql.

drop policy if exists "settings_public_read" on app_settings;
create policy "settings_public_read" on app_settings for select
  using (
    key in (
      'wave_link', 'donations_enabled',
      'biography_text', 'biography_subtitle', 'biography_teachings_label',
      'biography_series_label', 'biography_chronology', 'biography_photo_archives_count',
      'contact_email', 'contact_phone', 'contact_location',
      'contact_quick_link_image', 'contact_quick_link_url', 'contact_quick_link_label',
      'contact_email_image', 'contact_email_link',
      'share_link', 'share_message',
      'privacy_policy_text',
      'donation_card_title', 'donation_card_subtitle'
    )
    or is_principal(auth.uid())
  );
