-- Kaaduk Serigne Saam Mbaye — Supabase schema (MVP)
-- Run this in the Supabase SQL editor of a fresh project.

create extension if not exists pgcrypto;

-- ============================================================
-- 1. TABLES
-- ============================================================

create table if not exists categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text,
  created_at timestamptz not null default now()
);

create table if not exists series (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category_id uuid references categories(id) on delete set null,
  description text,
  created_at timestamptz not null default now()
);

create table if not exists admins (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  role text not null check (role in ('principal', 'admin_audio', 'admin_transcription')),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists audios (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  category_id uuid references categories(id) on delete set null,
  series_id uuid references series(id) on delete set null,
  audio_url text not null,
  image_url text,
  duration_seconds integer not null default 0,
  transcription_wolof text,
  translation_fr text,
  status text not null default 'draft' check (status in ('draft', 'published', 'trash')),
  created_by uuid references admins(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table if not exists action_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid references admins(id) on delete set null,
  action text not null,
  target_type text not null,
  target_id text,
  result text not null default 'success',
  created_at timestamptz not null default now()
);

create table if not exists app_settings (
  key text primary key,
  value jsonb not null
);

-- ============================================================
-- 2. HELPER FUNCTIONS
-- ============================================================

-- security definer so RLS policies can check role without recursive RLS on `admins`
create or replace function get_admin_role(uid uuid)
returns text
language sql
security definer
set search_path = public
stable
as $$
  select role from admins where id = uid and active = true;
$$;

create or replace function is_principal(uid uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select coalesce(get_admin_role(uid) = 'principal', false);
$$;

create or replace function is_active_admin(uid uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select get_admin_role(uid) is not null;
$$;

-- keep updated_at fresh on audios
create or replace function set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_audios_updated_at on audios;
create trigger trg_audios_updated_at
  before update on audios
  for each row execute function set_updated_at();

-- ============================================================
-- 3. ROW LEVEL SECURITY
-- ============================================================

alter table categories enable row level security;
alter table series enable row level security;
alter table admins enable row level security;
alter table audios enable row level security;
alter table action_logs enable row level security;
alter table app_settings enable row level security;

-- categories: public read, admin_audio+ write
create policy "categories_public_read" on categories for select using (true);
create policy "categories_admin_write" on categories for insert
  with check (is_active_admin(auth.uid()));
create policy "categories_admin_update" on categories for update
  using (is_active_admin(auth.uid()));
create policy "categories_admin_delete" on categories for delete
  using (is_principal(auth.uid()));

-- series: same shape as categories
create policy "series_public_read" on series for select using (true);
create policy "series_admin_write" on series for insert
  with check (is_active_admin(auth.uid()));
create policy "series_admin_update" on series for update
  using (is_active_admin(auth.uid()));
create policy "series_admin_delete" on series for delete
  using (is_principal(auth.uid()));

-- admins: only principal manages the admins table; admins can read their own row
create policy "admins_self_read" on admins for select
  using (id = auth.uid() or is_principal(auth.uid()));
create policy "admins_principal_write" on admins for insert
  with check (is_principal(auth.uid()));
create policy "admins_principal_update" on admins for update
  using (is_principal(auth.uid()));
create policy "admins_principal_delete" on admins for delete
  using (is_principal(auth.uid()));

-- audios: public reads only published rows; writes per §5.4 permission table
create policy "audios_public_read_published" on audios for select
  using (status = 'published' or is_active_admin(auth.uid()));
create policy "audios_admin_insert" on audios for insert
  with check (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "audios_admin_update" on audios for update
  using (
    get_admin_role(auth.uid()) in ('principal', 'admin_audio')
    or (get_admin_role(auth.uid()) = 'admin_transcription')
  );
-- hard delete restricted to principal only (sub-admins may only set status='trash' via update)
create policy "audios_principal_delete" on audios for delete
  using (is_principal(auth.uid()));

-- action_logs: any active admin can insert (their own actions); only principal reads
create policy "logs_admin_insert" on action_logs for insert
  with check (is_active_admin(auth.uid()) and admin_id = auth.uid());
create policy "logs_principal_read" on action_logs for select
  using (is_principal(auth.uid()));

-- app_settings: public may read only the whitelisted public keys; principal manages all
create policy "settings_public_read" on app_settings for select
  using (key in ('wave_link', 'donations_enabled', 'biography_text') or is_principal(auth.uid()));
create policy "settings_principal_write" on app_settings for insert
  with check (is_principal(auth.uid()));
create policy "settings_principal_update" on app_settings for update
  using (is_principal(auth.uid()));
create policy "settings_principal_delete" on app_settings for delete
  using (is_principal(auth.uid()));

-- ============================================================
-- 4. STORAGE BUCKETS
-- ============================================================

insert into storage.buckets (id, name, public)
values ('audio-files', 'audio-files', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('images', 'images', true)
on conflict (id) do nothing;

create policy "audio_files_public_read" on storage.objects for select
  using (bucket_id = 'audio-files');
create policy "audio_files_admin_write" on storage.objects for insert
  with check (bucket_id = 'audio-files' and is_active_admin(auth.uid()));
create policy "audio_files_admin_update" on storage.objects for update
  using (bucket_id = 'audio-files' and is_active_admin(auth.uid()));
create policy "audio_files_principal_delete" on storage.objects for delete
  using (bucket_id = 'audio-files' and is_principal(auth.uid()));

create policy "images_public_read" on storage.objects for select
  using (bucket_id = 'images');
create policy "images_admin_write" on storage.objects for insert
  with check (bucket_id = 'images' and is_active_admin(auth.uid()));
create policy "images_admin_update" on storage.objects for update
  using (bucket_id = 'images' and is_active_admin(auth.uid()));
create policy "images_principal_delete" on storage.objects for delete
  using (bucket_id = 'images' and is_principal(auth.uid()));

-- ============================================================
-- 5. SEED DATA
-- ============================================================

insert into app_settings (key, value) values
  ('wave_link', '""'::jsonb),
  ('donations_enabled', 'false'::jsonb),
  ('biography_text', '"Biographie à venir."'::jsonb)
on conflict (key) do nothing;

insert into categories (name, slug, description) values
  ('Tawhid', 'tawhid', null),
  ('Fiqh', 'fiqh', null),
  ('Tafsir', 'tafsir', null),
  ('Hadith', 'hadith', null),
  ('Sira', 'sira', null),
  ('Spiritualité', 'spiritualite', null),
  ('Comportement', 'comportement', null),
  ('Ramadan', 'ramadan', null),
  ('Prière', 'priere', null),
  ('Famille', 'famille', null),
  ('Jeunesse', 'jeunesse', null)
on conflict (slug) do nothing;

-- ============================================================
-- 6. FIRST PRINCIPAL ADMIN (manual step)
-- ============================================================
-- 1. In Supabase Auth, create a user (email/password) for the principal admin.
-- 2. Then run, substituting the user's UUID from auth.users:
--
--   insert into admins (id, display_name, role)
--   values ('00000000-0000-0000-0000-000000000000', 'Admin Principal', 'principal');
--
-- 3. Optionally enroll TOTP MFA for that user from the app's admin login screen.
