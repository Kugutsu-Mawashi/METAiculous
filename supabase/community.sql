-- METAiculous member accounts and personal Tiermaker lists.
-- Run in Supabase SQL Editor after reviewing the policies below.
-- This migration deliberately leaves public.tiermaker_state and tiermaker-images unchanged.

create table if not exists public.member_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  discord_id text unique,
  username text not null,
  avatar_url text,
  bio text not null default '',
  profile_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.member_profiles enable row level security;

drop policy if exists "Members can read their own profile" on public.member_profiles;
create policy "Members can read their own profile"
on public.member_profiles for select to authenticated
using (auth.uid() = user_id);

drop policy if exists "Public profiles are visible" on public.member_profiles;
-- Public profile data is exposed only through a safe function below; Discord IDs
-- and account identifiers are never included in public profile responses.

create or replace function public.get_public_member_profile(p_username text)
returns table (
  username text,
  avatar_url text,
  bio text,
  created_at timestamptz
)
language sql
security definer
set search_path = public
stable
as $$
  select p.username, p.avatar_url, p.bio, p.created_at
  from public.member_profiles p
  where p.profile_public = true
    and lower(p.username) = lower(p_username)
  limit 1;
$$;

revoke all on function public.get_public_member_profile(text) from public;
grant execute on function public.get_public_member_profile(text) to anon, authenticated;

drop policy if exists "Members can create their own profile" on public.member_profiles;
create policy "Members can create their own profile"
on public.member_profiles for insert to authenticated
with check (auth.uid() = user_id);

drop policy if exists "Members can update their own profile" on public.member_profiles;
create policy "Members can update their own profile"
on public.member_profiles for update to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

create table if not exists public.member_tier_lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default 'Untitled Tier List',
  content jsonb not null default '{}'::jsonb,
  visibility text not null default 'private'
    check (visibility in ('private','unlisted','public')),
  share_slug text unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz,
  constraint member_tier_lists_share_slug_required
    check (visibility <> 'unlisted' or share_slug is not null)
);

create index if not exists member_tier_lists_owner_updated
  on public.member_tier_lists(user_id, updated_at desc);
create index if not exists member_tier_lists_public_updated
  on public.member_tier_lists(updated_at desc)
  where visibility = 'public';

alter table public.member_tier_lists enable row level security;

drop policy if exists "Owners can read their lists" on public.member_tier_lists;
create policy "Owners can read their lists"
on public.member_tier_lists for select to authenticated
using (auth.uid() = user_id);

drop policy if exists "Public lists can be read" on public.member_tier_lists;
create policy "Public lists can be read"
on public.member_tier_lists for select to anon, authenticated
using (visibility = 'public');

drop policy if exists "Owners can create lists" on public.member_tier_lists;
create policy "Owners can create lists"
on public.member_tier_lists for insert to authenticated
with check (auth.uid() = user_id);

drop policy if exists "Owners can update lists" on public.member_tier_lists;
create policy "Owners can update lists"
on public.member_tier_lists for update to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

drop policy if exists "Owners can delete lists" on public.member_tier_lists;
create policy "Owners can delete lists"
on public.member_tier_lists for delete to authenticated
using (auth.uid() = user_id);

-- Unlisted lists are deliberately not selectable through the table API.
-- This RPC reveals one only when the exact, unguessable share slug is supplied.
create or replace function public.get_unlisted_tier_list(p_share_slug text)
returns setof public.member_tier_lists
language sql
security definer
set search_path = public
stable
as $$
  select *
  from public.member_tier_lists
  where visibility = 'unlisted'
    and share_slug = p_share_slug
  limit 1;
$$;

revoke all on function public.get_unlisted_tier_list(text) from public;
grant execute on function public.get_unlisted_tier_list(text) to anon, authenticated;

-- Member uploads are private by default. Store objects under <auth.uid()>/...
insert into storage.buckets (id, name, public)
values ('member-tiermaker-files', 'member-tiermaker-files', false)
on conflict (id) do update set public = false;

drop policy if exists "Members read their own tiermaker files" on storage.objects;
create policy "Members read their own tiermaker files"
on storage.objects for select to authenticated
using (
  bucket_id = 'member-tiermaker-files'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Members upload their own tiermaker files" on storage.objects;
create policy "Members upload their own tiermaker files"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'member-tiermaker-files'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Members update their own tiermaker files" on storage.objects;
create policy "Members update their own tiermaker files"
on storage.objects for update to authenticated
using (
  bucket_id = 'member-tiermaker-files'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'member-tiermaker-files'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Members delete their own tiermaker files" on storage.objects;
create policy "Members delete their own tiermaker files"
on storage.objects for delete to authenticated
using (
  bucket_id = 'member-tiermaker-files'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Important:
-- 1. Do not grant ordinary members access to public.tiermaker_state writes.
-- 2. Do not use user_metadata/app_metadata supplied by the browser for admin checks.
-- 3. Account deletion must be performed by a trusted server-side function using
--    the Supabase service role, after removing the user's Storage objects.
