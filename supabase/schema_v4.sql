-- Kaaduk Serigne Saam Mbaye — Version 4 additions: play-count tracking
-- Run this AFTER schema.sql, schema_v2.sql and schema_v3.sql, in the same
-- Supabase project's SQL editor.
--
-- Powers the Home screen's "Les plus écoutés" section with a real count
-- instead of invented numbers. Listeners have no account, so the increment
-- is exposed as a SECURITY DEFINER function (rather than a blanket UPDATE
-- grant on `audios`) — anon/authenticated callers can only ever bump the
-- counter for one row, never edit a title, url, or any other column.

alter table audios add column if not exists play_count integer not null default 0;

create or replace function increment_play_count(audio_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update audios set play_count = play_count + 1 where id = audio_id;
end;
$$;

grant execute on function increment_play_count(uuid) to anon, authenticated;
