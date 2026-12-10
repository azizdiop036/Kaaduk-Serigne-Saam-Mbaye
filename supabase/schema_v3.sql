-- Kaaduk Serigne Saam Mbaye — Version 3 additions: Xassida (PDF books)
-- Run this AFTER schema.sql and schema_v2.sql, in the same Supabase
-- project's SQL editor. Reuses the get_admin_role / is_principal /
-- is_active_admin helper functions already created by schema.sql.

-- ============================================================
-- 1. TABLE
-- ============================================================

create table if not exists xassidas (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  pdf_url text not null,
  created_by uuid references admins(id) on delete set null,
  created_at timestamptz not null default now()
);

-- ============================================================
-- 2. ROW LEVEL SECURITY
-- ============================================================

alter table xassidas enable row level security;

-- xassidas: public read, admin_audio+ write, principal delete
create policy "xassidas_public_read" on xassidas for select using (true);
create policy "xassidas_admin_insert" on xassidas for insert
  with check (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "xassidas_admin_update" on xassidas for update
  using (get_admin_role(auth.uid()) in ('principal', 'admin_audio'));
create policy "xassidas_principal_delete" on xassidas for delete
  using (is_principal(auth.uid()));

-- ============================================================
-- 3. STORAGE BUCKET (PDF documents)
-- ============================================================

insert into storage.buckets (id, name, public)
values ('documents', 'documents', true)
on conflict (id) do nothing;

create policy "documents_public_read" on storage.objects for select
  using (bucket_id = 'documents');
create policy "documents_admin_write" on storage.objects for insert
  with check (bucket_id = 'documents' and is_active_admin(auth.uid()));
create policy "documents_admin_update" on storage.objects for update
  using (bucket_id = 'documents' and is_active_admin(auth.uid()));
create policy "documents_principal_delete" on storage.objects for delete
  using (bucket_id = 'documents' and is_principal(auth.uid()));
