-- CivicConnect: identity + RBAC foundation.
-- Extensions, enums, profiles/departments/badges, RLS scaffolding, promote_user RPC.

create extension if not exists postgis;
create extension if not exists pgcrypto;
create extension if not exists vector;
create extension if not exists pg_net;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.user_role as enum ('citizen', 'official', 'moderator', 'admin');

-- ---------------------------------------------------------------------------
-- Departments (referenced by profiles, so declared first)
-- ---------------------------------------------------------------------------
create table public.departments (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  contact_email text,
  jurisdiction_locality text,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Profiles (extends auth.users)
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  avatar_url text,
  locality text,
  role public.user_role not null default 'citizen',
  department_id uuid references public.departments(id),
  reputation_points int not null default 0,
  notification_prefs jsonb not null default '{"muted_categories": [], "muted_types": []}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index profiles_locality_idx on public.profiles(locality);
create index profiles_role_idx on public.profiles(role);
create index profiles_department_idx on public.profiles(department_id);

-- Auto-create profile row on new auth user.
create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer as $$
begin
  insert into public.profiles (id, full_name, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name'),
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do nothing;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- ---------------------------------------------------------------------------
-- Badges
-- ---------------------------------------------------------------------------
create table public.badges (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  description text,
  icon text,
  criteria jsonb not null,  -- { "type": "verified_reports", "count": 10 } etc.
  created_at timestamptz not null default now()
);

create table public.user_badges (
  user_id uuid not null references public.profiles(id) on delete cascade,
  badge_id uuid not null references public.badges(id) on delete cascade,
  awarded_at timestamptz not null default now(),
  primary key (user_id, badge_id)
);

-- ---------------------------------------------------------------------------
-- Helper: current user's role (used in RLS policies)
-- ---------------------------------------------------------------------------
create or replace function public.current_role()
returns public.user_role
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid();
$$;

create or replace function public.current_department()
returns uuid
language sql stable security definer set search_path = public as $$
  select department_id from public.profiles where id = auth.uid();
$$;

-- ---------------------------------------------------------------------------
-- Admin-only RPC: promote a user
-- ---------------------------------------------------------------------------
create or replace function public.promote_user(
  target_uuid uuid,
  new_role public.user_role,
  new_department uuid default null
) returns void language plpgsql security definer as $$
begin
  if public.current_role() <> 'admin' then
    raise exception 'permission denied: admin role required';
  end if;
  update public.profiles
     set role = new_role,
         department_id = new_department,
         updated_at = now()
   where id = target_uuid;
end $$;

revoke all on function public.promote_user(uuid, public.user_role, uuid) from public;
grant execute on function public.promote_user(uuid, public.user_role, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.departments enable row level security;
alter table public.badges enable row level security;
alter table public.user_badges enable row level security;

-- Profiles: anyone can read (public directory), only owner can update, insert via trigger only.
create policy profiles_read_all on public.profiles for select using (true);
create policy profiles_update_own on public.profiles for update
  using (id = auth.uid())
  with check (id = auth.uid() and role = (select role from public.profiles where id = auth.uid()));
-- (Role field is guarded — a user cannot elevate themselves; promote_user RPC is the only path.)

-- Departments: read-all, admin-only write.
create policy departments_read_all on public.departments for select using (true);
create policy departments_admin_write on public.departments for all
  using (public.current_role() = 'admin')
  with check (public.current_role() = 'admin');

-- Badges: read-all, admin-only write.
create policy badges_read_all on public.badges for select using (true);
create policy badges_admin_write on public.badges for all
  using (public.current_role() = 'admin')
  with check (public.current_role() = 'admin');

-- User badges: users see their own; award is trigger-driven (service role).
create policy user_badges_read_own on public.user_badges for select
  using (user_id = auth.uid() or public.current_role() in ('moderator', 'admin'));
