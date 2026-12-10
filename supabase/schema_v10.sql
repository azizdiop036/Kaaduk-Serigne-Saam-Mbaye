-- Kaddug Seriñ Saam Mbay — Version 10: optional link on notifications.
--
-- Lets the admin attach a link to a notification (e.g. the Play Store
-- page for an "update available" message). Tapping the notification —
-- in the app's list or the phone's notification — opens that link.
--
-- Run this in the same Supabase project's SQL editor, after schema.sql
-- through schema_v9.sql. Safe to re-run.

alter table notifications add column if not exists link_url text;
