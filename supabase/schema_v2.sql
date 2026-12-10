-- Kaaduk Serigne Saam Mbaye — Version 2 additions
-- Run this AFTER schema.sql, in the same Supabase project's SQL editor.
-- Reuses the get_admin_role / is_principal / is_active_admin helper
-- functions already created by schema.sql.

-- ============================================================
-- 1. TABLES
-- ============================================================

create table if not exists citations (
  id uuid primary key default gen_random_uuid(),
  text text not null,
  source text,
  category_id uuid references categories(id) on delete set null,
  related_audio_id uuid references audios(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists notifications (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  created_by uuid references admins(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists quran_links (
  id uuid primary key default gen_random_uuid(),
  surah integer not null check (surah between 1 and 114),
  ayah integer not null check (ayah > 0),
  note text,
  audio_id uuid not null references audios(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists learning_paths (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  level text not null default 'debutant' check (level in ('debutant', 'intermediaire', 'avance')),
  status text not null default 'draft' check (status in ('draft', 'published')),
  created_at timestamptz not null default now()
);

create table if not exists learning_path_items (
  id uuid primary key default gen_random_uuid(),
  path_id uuid not null references learning_paths(id) on delete cascade,
  audio_id uuid not null references audios(id) on delete cascade,
  position integer not null default 0
);

-- ============================================================
-- 2. ROW LEVEL SECURITY
-- ============================================================

alter table citations enable row level security;
alter table notifications enable row level security;
alter table quran_links enable row level security;
alter table learning_paths enable row level security;
alter table learning_path_items enable row level security;

-- citations: public read, admin_audio+ write, principal delete
create policy "citations_public_read" on citations for select using (true);
create policy "citations_admin_insert" on citations for insert
  with check (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "citations_admin_update" on citations for update
  using (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "citations_principal_delete" on citations for delete
  using (is_principal(auth.uid()));

-- notifications: public read, any active admin can send
create policy "notifications_public_read" on notifications for select using (true);
create policy "notifications_admin_insert" on notifications for insert
  with check (is_active_admin(auth.uid()) and created_by = auth.uid());
create policy "notifications_principal_delete" on notifications for delete
  using (is_principal(auth.uid()));

-- quran_links: public read, admin_audio+ write, principal delete
create policy "quran_links_public_read" on quran_links for select using (true);
create policy "quran_links_admin_insert" on quran_links for insert
  with check (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "quran_links_admin_update" on quran_links for update
  using (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "quran_links_principal_delete" on quran_links for delete
  using (is_principal(auth.uid()));

-- learning_paths: public read of published, admin_audio+ manage, principal delete
create policy "learning_paths_public_read" on learning_paths for select
  using (status = 'published' or is_active_admin(auth.uid()));
create policy "learning_paths_admin_insert" on learning_paths for insert
  with check (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "learning_paths_admin_update" on learning_paths for update
  using (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "learning_paths_principal_delete" on learning_paths for delete
  using (is_principal(auth.uid()));

-- learning_path_items: readable if the parent path is readable; managed like the path
create policy "learning_path_items_public_read" on learning_path_items for select
  using (
    exists (
      select 1 from learning_paths p
      where p.id = path_id and (p.status = 'published' or is_active_admin(auth.uid()))
    )
  );
create policy "learning_path_items_admin_insert" on learning_path_items for insert
  with check (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "learning_path_items_admin_update" on learning_path_items for update
  using (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "learning_path_items_admin_delete" on learning_path_items for delete
  using (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));

-- ============================================================
-- 3. REALTIME (for the in-app/local notification pipeline)
-- ============================================================

alter publication supabase_realtime add table notifications;
