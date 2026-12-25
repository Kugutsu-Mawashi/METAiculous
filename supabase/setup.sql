-- Run once in Supabase SQL Editor. Disable public sign-ups in Auth settings and create your admin user in the dashboard.
create table if not exists public.tiermaker_state (
 id text primary key check(id='main'),
 user_id uuid not null references auth.users(id) on delete cascade,
 draft jsonb not null,
 published jsonb,
 updated_at timestamptz default now(),
 published_at timestamptz
);
alter table public.tiermaker_state enable row level security;
drop policy if exists "public published read" on public.tiermaker_state;
create policy "public published read" on public.tiermaker_state for select to anon,authenticated using(published is not null);
drop policy if exists "admin own read" on public.tiermaker_state;
create policy "admin own read" on public.tiermaker_state for select to authenticated using(auth.uid()=user_id);
drop policy if exists "admin insert" on public.tiermaker_state;
create policy "admin insert" on public.tiermaker_state for insert to authenticated with check(auth.uid()=user_id);
drop policy if exists "admin update" on public.tiermaker_state;
create policy "admin update" on public.tiermaker_state for update to authenticated using(auth.uid()=user_id) with check(auth.uid()=user_id);
drop policy if exists "admin delete" on public.tiermaker_state;
create policy "admin delete" on public.tiermaker_state for delete to authenticated using(auth.uid()=user_id);
insert into storage.buckets(id,name,public) values('tiermaker-images','tiermaker-images',true) on conflict(id) do update set public=true;
drop policy if exists "public image read" on storage.objects;
create policy "public image read" on storage.objects for select to anon,authenticated using(bucket_id='tiermaker-images');
drop policy if exists "admin image upload" on storage.objects;
create policy "admin image upload" on storage.objects for insert to authenticated with check(bucket_id='tiermaker-images' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "admin image update" on storage.objects;
create policy "admin image update" on storage.objects for update to authenticated using(bucket_id='tiermaker-images' and (storage.foldername(name))[1]=auth.uid()::text) with check(bucket_id='tiermaker-images' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "admin image delete" on storage.objects;
create policy "admin image delete" on storage.objects for delete to authenticated using(bucket_id='tiermaker-images' and (storage.foldername(name))[1]=auth.uid()::text);

-- Bootstrap the METAiculous administrator after creating this email in
-- Supabase Authentication > Users. This creates an empty editable ranking.
insert into public.tiermaker_state (id, user_id, draft, published)
select
  'main',
  u.id,
  '{"title":"My Horror Game Tier List","tiers":[],"images":[]}'::jsonb,
  null
from auth.users u
where lower(u.email) = lower('spoof.meta@proton.me')
on conflict (id) do nothing;
