-- Kaaduk Serigne Saam Mbaye — Version 8: an audio can belong to several
-- categories, not just one.
--
-- Adds a many-to-many join table (audio_categories) and backfills it from
-- the existing single `audios.category_id` column so nothing already
-- categorized is lost. The old `audios.category_id` column is left in
-- place (harmless, unused going forward) rather than dropped — a DROP
-- COLUMN is destructive and irreversible, and keeping it costs nothing.
--
-- Run this in the same Supabase project's SQL editor, after schema.sql
-- through schema_v7.sql.

create table if not exists audio_categories (
  audio_id uuid not null references audios(id) on delete cascade,
  category_id uuid not null references categories(id) on delete cascade,
  primary key (audio_id, category_id)
);

alter table audio_categories enable row level security;

drop policy if exists "audio_categories_public_read" on audio_categories;
create policy "audio_categories_public_read" on audio_categories for select
  using (true);

drop policy if exists "audio_categories_admin_write" on audio_categories;
create policy "audio_categories_admin_write" on audio_categories for insert
  with check (is_active_admin(auth.uid()));

drop policy if exists "audio_categories_admin_update" on audio_categories;
create policy "audio_categories_admin_update" on audio_categories for update
  using (is_active_admin(auth.uid()));

drop policy if exists "audio_categories_admin_delete" on audio_categories;
create policy "audio_categories_admin_delete" on audio_categories for delete
  using (is_active_admin(auth.uid()));

-- Backfill: every audio that already had a single category keeps it,
-- now expressed as one row in the join table. Safe to re-run.
insert into audio_categories (audio_id, category_id)
select id, category_id from audios
where category_id is not null
on conflict (audio_id, category_id) do nothing;
