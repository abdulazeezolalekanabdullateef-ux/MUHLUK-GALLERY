-- MUHLUK GALLERY: additive schema for the existing MUHLUK Supabase project.
-- Review before running. This script creates only gallery_* objects and two new storage buckets.
-- It does not alter existing customer, quotation, order, portfolio, auth, or storage data.

create extension if not exists pgcrypto;

create table if not exists public.gallery_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.gallery_designs (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  slug text not null unique,
  description text,
  category_id uuid references public.gallery_categories(id) on delete set null,
  original_path text not null,
  preview_path text not null,
  preview_url text not null,
  status text not null default 'draft' check (status in ('draft','published','archived')),
  is_featured boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.gallery_tags (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique
);

create table if not exists public.gallery_design_tags (
  design_id uuid not null references public.gallery_designs(id) on delete cascade,
  tag_id uuid not null references public.gallery_tags(id) on delete cascade,
  primary key (design_id, tag_id)
);

create table if not exists public.gallery_events (
  id uuid primary key default gen_random_uuid(),
  design_id uuid references public.gallery_designs(id) on delete set null,
  event_type text not null check (event_type in ('view','category_view','quote_click')),
  created_at timestamptz not null default now()
);

create table if not exists public.gallery_testimonials (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,
  quote text not null,
  role_label text,
  is_published boolean not null default false,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.gallery_admin_logs (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid,
  action text not null,
  design_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists gallery_designs_public_idx on public.gallery_designs(status, is_featured desc, created_at desc);
create index if not exists gallery_events_type_idx on public.gallery_events(event_type, created_at desc);
create index if not exists gallery_designs_category_idx on public.gallery_designs(category_id);

-- Seed categories without overwriting existing values.
insert into public.gallery_categories(name,slug,sort_order) values
('Logos','logos',1),('Flyers','flyers',2),('Business Cards','business-cards',3),
('Banners','banners',4),('Posters','posters',5),('Social Media Designs','social-media-designs',6),
('Certificates','certificates',7),('Invitations','invitations',8),('Brochures','brochures',9),
('Letterheads','letterheads',10),('Product Packaging','product-packaging',11),('Menus','menus',12),
('Book Covers','book-covers',13),('Presentations','presentations',14),('Custom Graphics','custom-graphics',15)
on conflict (slug) do nothing;

-- Timestamp maintenance.
create or replace function public.gallery_set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;
drop trigger if exists gallery_designs_updated_at on public.gallery_designs;
create trigger gallery_designs_updated_at before update on public.gallery_designs
for each row execute function public.gallery_set_updated_at();

alter table public.gallery_categories enable row level security;
alter table public.gallery_designs enable row level security;
alter table public.gallery_tags enable row level security;
alter table public.gallery_design_tags enable row level security;
alter table public.gallery_events enable row level security;
alter table public.gallery_testimonials enable row level security;
alter table public.gallery_admin_logs enable row level security;

-- Public read is limited to active categories and published designs.
drop policy if exists "gallery categories public read" on public.gallery_categories;
create policy "gallery categories public read" on public.gallery_categories for select to anon, authenticated using (is_active = true);
drop policy if exists "gallery categories admin manage" on public.gallery_categories;
create policy "gallery categories admin manage" on public.gallery_categories for all to authenticated using (public.is_site_admin()) with check (public.is_site_admin());

drop policy if exists "gallery designs public read published" on public.gallery_designs;
create policy "gallery designs public read published" on public.gallery_designs for select to anon, authenticated using (status = 'published');
drop policy if exists "gallery designs admin manage" on public.gallery_designs;
create policy "gallery designs admin manage" on public.gallery_designs for all to authenticated using (public.is_site_admin()) with check (public.is_site_admin());

drop policy if exists "gallery tags public read" on public.gallery_tags;
create policy "gallery tags public read" on public.gallery_tags for select to anon, authenticated using (true);
drop policy if exists "gallery tags admin manage" on public.gallery_tags;
create policy "gallery tags admin manage" on public.gallery_tags for all to authenticated using (public.is_site_admin()) with check (public.is_site_admin());

drop policy if exists "gallery design tags public read" on public.gallery_design_tags;
create policy "gallery design tags public read" on public.gallery_design_tags for select to anon, authenticated using (
  exists (select 1 from public.gallery_designs d where d.id = design_id and d.status = 'published')
);
drop policy if exists "gallery design tags admin manage" on public.gallery_design_tags;
create policy "gallery design tags admin manage" on public.gallery_design_tags for all to authenticated using (public.is_site_admin()) with check (public.is_site_admin());

-- Anonymous view tracking. Keep event data minimal: no email, IP, or user profile.
drop policy if exists "gallery events public insert" on public.gallery_events;
create policy "gallery events public insert" on public.gallery_events for insert to anon, authenticated with check (event_type in ('view','category_view','quote_click'));
drop policy if exists "gallery events admin read" on public.gallery_events;
create policy "gallery events admin read" on public.gallery_events for select to authenticated using (public.is_site_admin());

drop policy if exists "gallery testimonials public read" on public.gallery_testimonials;
create policy "gallery testimonials public read" on public.gallery_testimonials for select to anon, authenticated using (is_published = true);
drop policy if exists "gallery testimonials admin manage" on public.gallery_testimonials;
create policy "gallery testimonials admin manage" on public.gallery_testimonials for all to authenticated using (public.is_site_admin()) with check (public.is_site_admin());

drop policy if exists "gallery admin logs admin read" on public.gallery_admin_logs;
create policy "gallery admin logs admin read" on public.gallery_admin_logs for select to authenticated using (public.is_site_admin());
drop policy if exists "gallery admin logs admin insert" on public.gallery_admin_logs;
create policy "gallery admin logs admin insert" on public.gallery_admin_logs for insert to authenticated with check (public.is_site_admin());

-- New buckets only. Originals are private; previews contain watermarked derivatives only.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('gallery-originals','gallery-originals',false,15728640,array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('gallery-previews','gallery-previews',true,15728640,array['image/jpeg'])
on conflict (id) do nothing;

drop policy if exists "gallery originals admin read" on storage.objects;
create policy "gallery originals admin read" on storage.objects for select to authenticated
using (bucket_id = 'gallery-originals' and public.is_site_admin());
drop policy if exists "gallery originals admin insert" on storage.objects;
create policy "gallery originals admin insert" on storage.objects for insert to authenticated
with check (bucket_id = 'gallery-originals' and public.is_site_admin());
drop policy if exists "gallery originals admin delete" on storage.objects;
create policy "gallery originals admin delete" on storage.objects for delete to authenticated
using (bucket_id = 'gallery-originals' and public.is_site_admin());

drop policy if exists "gallery previews public read" on storage.objects;
create policy "gallery previews public read" on storage.objects for select to anon, authenticated
using (bucket_id = 'gallery-previews');
drop policy if exists "gallery previews admin insert" on storage.objects;
create policy "gallery previews admin insert" on storage.objects for insert to authenticated
with check (bucket_id = 'gallery-previews' and public.is_site_admin());
drop policy if exists "gallery previews admin delete" on storage.objects;
create policy "gallery previews admin delete" on storage.objects for delete to authenticated
using (bucket_id = 'gallery-previews' and public.is_site_admin());

-- Note: confirm public.is_site_admin() exists and returns boolean in this Supabase project
-- before applying. The existing MUHLUK site package indicates that it does.
