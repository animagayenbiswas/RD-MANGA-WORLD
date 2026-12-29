-- BL MANGA WORLD OFFICIAL: Supabase schema
-- Run in Supabase SQL Editor. Review before production use.
create extension if not exists pgcrypto;
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'reader' check (role in ('reader','creator','admin')),
  created_at timestamptz not null default now()
);
create table if not exists public.creator_payout_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  upi_id text not null,
  consented_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.manga (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  description text not null default '',
  language text not null,
  genre text not null,
  cover_url text,
  status text not null default 'pending' check (status in ('pending','published','rejected')),
  created_at timestamptz not null default now()
);
create table if not exists public.chapters (
  id uuid primary key default gen_random_uuid(),
  manga_id uuid not null references public.manga(id) on delete cascade,
  title text not null,
  chapter_number integer not null,
  page_urls jsonb not null default '[]'::jsonb,
  status text not null default 'pending' check (status in ('pending','published','rejected')),
  created_at timestamptz not null default now(),
  unique(manga_id, chapter_number)
);
create table if not exists public.creator_earnings (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  amount_paise bigint not null check (amount_paise >= 0),
  description text not null default '',
  created_at timestamptz not null default now()
);
create table if not exists public.creator_payouts (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  amount_paise bigint not null check (amount_paise > 0),
  status text not null default 'Pending' check (status in ('Pending','Verified','Paid')),
  reference_note text,
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
alter table public.profiles enable row level security;
alter table public.creator_payout_profiles enable row level security;
alter table public.manga enable row level security;
alter table public.chapters enable row level security;
alter table public.creator_earnings enable row level security;
alter table public.creator_payouts enable row level security;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.profiles where id=auth.uid() and role='admin');
$$;
drop policy if exists "profile read self or admin" on public.profiles;
create policy "profile read self or admin" on public.profiles for select using (id=auth.uid() or public.is_admin());
drop policy if exists "profile update self" on public.profiles;
create policy "profile update self" on public.profiles for update using (id=auth.uid()) with check (id=auth.uid() and role <> 'admin');
drop policy if exists "payout profile self or admin read" on public.creator_payout_profiles;
create policy "payout profile self or admin read" on public.creator_payout_profiles for select using (user_id=auth.uid() or public.is_admin());
drop policy if exists "payout profile self insert" on public.creator_payout_profiles;
create policy "payout profile self insert" on public.creator_payout_profiles for insert with check (user_id=auth.uid());
drop policy if exists "payout profile self update" on public.creator_payout_profiles;
create policy "payout profile self update" on public.creator_payout_profiles for update using (user_id=auth.uid()) with check (user_id=auth.uid());
drop policy if exists "published manga public or creator/admin" on public.manga;
create policy "published manga public or creator/admin" on public.manga for select using (status='published' or creator_id=auth.uid() or public.is_admin());
drop policy if exists "creator submit manga" on public.manga;
create policy "creator submit manga" on public.manga for insert with check (creator_id=auth.uid());
drop policy if exists "creator edit pending manga" on public.manga;
create policy "creator edit pending manga" on public.manga for update using (creator_id=auth.uid() and status='pending') with check (creator_id=auth.uid() and status='pending');
drop policy if exists "admin moderate manga" on public.manga;
create policy "admin moderate manga" on public.manga for update using (public.is_admin()) with check (public.is_admin());
drop policy if exists "published chapters public or owner" on public.chapters;
create policy "published chapters public or owner" on public.chapters for select using (status='published' or exists(select 1 from public.manga m where m.id=manga_id and (m.creator_id=auth.uid() or public.is_admin())));
drop policy if exists "creator add chapters" on public.chapters;
create policy "creator add chapters" on public.chapters for insert with check (exists(select 1 from public.manga m where m.id=manga_id and m.creator_id=auth.uid()));
drop policy if exists "earnings self or admin" on public.creator_earnings;
create policy "earnings self or admin" on public.creator_earnings for select using (creator_id=auth.uid() or public.is_admin());
drop policy if exists "payouts self or admin read" on public.creator_payouts;
create policy "payouts self or admin read" on public.creator_payouts for select using (creator_id=auth.uid() or public.is_admin());
drop policy if exists "admin insert payouts" on public.creator_payouts;
create policy "admin insert payouts" on public.creator_payouts for insert with check (public.is_admin());
drop policy if exists "admin update payouts" on public.creator_payouts;
create policy "admin update payouts" on public.creator_payouts for update using (public.is_admin()) with check (public.is_admin());
-- Signup trigger: create profile and private payout record from signup metadata.
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,display_name,role) values(new.id,coalesce(new.raw_user_meta_data->>'display_name',''), 'creator') on conflict(id) do nothing;
 if nullif(new.raw_user_meta_data->>'upi_id','') is not null then
  insert into public.creator_payout_profiles(user_id,email,upi_id) values(new.id,new.email,new.raw_user_meta_data->>'upi_id') on conflict(user_id) do update set email=excluded.email,upi_id=excluded.upi_id,updated_at=now();
 end if;
 return new;
end; $$;
drop trigger if exists on_auth_user_created_bl on auth.users;
create trigger on_auth_user_created_bl after insert on auth.users for each row execute procedure public.handle_new_user();
-- IMPORTANT: Promote the verified owner account manually from SQL Editor after signup:
-- update public.profiles set role='admin' where id=(select id from auth.users where email='OWNER_EMAIL_HERE');
-- Never expose the Supabase service_role key in frontend code.
