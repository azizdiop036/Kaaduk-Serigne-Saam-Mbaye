-- Kaaduk Serigne Saam Mbaye — Version 6: "Annonces" carousel on the Home
-- screen (promotional/info cards, distinct from the existing `notifications`
-- table which drives the bell icon + OS push).
--
-- Run this in the same Supabase project's SQL editor, after schema.sql
-- through schema_v5.sql.

create table if not exists announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text not null,
  image_url text,
  link_url text,
  link_label text not null default 'En savoir plus',
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_by uuid references admins(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table announcements enable row level security;

-- public read: only active announcements, anyone can see them
create policy "announcements_public_read" on announcements for select
  using (is_active or is_active_admin(auth.uid()));

create policy "announcements_admin_write" on announcements for insert
  with check (is_active_admin(auth.uid()));
create policy "announcements_admin_update" on announcements for update
  using (is_active_admin(auth.uid()));
create policy "announcements_admin_delete" on announcements for delete
  using (is_active_admin(auth.uid()));
