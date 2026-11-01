-- ============================================================================
--  Woof — schéma de la base de données (Supabase / PostgreSQL)
--  À coller UNE FOIS dans : Supabase → SQL Editor → New query → Run.
--  Peut être relancé sans risque (créations « if not exists », règles recréées).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------

-- Un profil par compte (id = identifiant du compte dans auth.users).
create table if not exists public.profiles (
  id                uuid primary key references auth.users (id) on delete cascade,
  first_name        text        not null default '' check (char_length(first_name) <= 60),
  companion         text        not null default 'Milo' check (companion in ('Milo', 'Luna', 'Oscar', 'Nougat', 'Réglisse', 'Cannelle')),
  avatar_is_initial boolean     not null default true,
  camera_enabled    boolean     not null default false,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

-- Lieux enregistrés (« Enregistrer ce lieu »).
create table if not exists public.favorites (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  name       text        not null check (char_length(name) <= 120),
  address    text        not null default '' check (char_length(address) <= 200),
  kind       text        not null default 'park' check (kind in ('park', 'museum', 'station')),
  lat        double precision check (lat between -90 and 90),
  lng        double precision check (lng between -180 and 180),
  created_at timestamptz not null default now(),
  unique (user_id, name, address)
);

-- Historique des balades terminées.
create table if not exists public.trips (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  destination_name    text        not null check (char_length(destination_name) <= 120),
  destination_address text        not null default '' check (char_length(destination_address) <= 200),
  duration_min        integer     not null check (duration_min between 0 and 1440),
  distance_m          integer     not null check (distance_m between 0 and 200000),
  completed_at        timestamptz not null default now()
);

create index if not exists favorites_user_idx on public.favorites (user_id, created_at desc);
create index if not exists trips_user_idx     on public.trips     (user_id, completed_at desc);

-- ---------------------------------------------------------------------------
-- 2. Sécurité : chaque utilisateur ne voit et ne modifie QUE ses propres lignes
-- ---------------------------------------------------------------------------
alter table public.profiles  enable row level security;
alter table public.favorites enable row level security;
alter table public.trips     enable row level security;

drop policy if exists "profil : lecture"       on public.profiles;
drop policy if exists "profil : création"      on public.profiles;
drop policy if exists "profil : modification"  on public.profiles;
create policy "profil : lecture"      on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy "profil : création"     on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
create policy "profil : modification" on public.profiles for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

drop policy if exists "favoris : lecture"      on public.favorites;
drop policy if exists "favoris : création"     on public.favorites;
drop policy if exists "favoris : modification" on public.favorites;
drop policy if exists "favoris : suppression"  on public.favorites;
create policy "favoris : lecture"      on public.favorites for select to authenticated using ((select auth.uid()) = user_id);
create policy "favoris : création"     on public.favorites for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "favoris : modification" on public.favorites for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "favoris : suppression"  on public.favorites for delete to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "trajets : lecture"      on public.trips;
drop policy if exists "trajets : création"     on public.trips;
drop policy if exists "trajets : suppression"  on public.trips;
create policy "trajets : lecture"     on public.trips for select to authenticated using ((select auth.uid()) = user_id);
create policy "trajets : création"    on public.trips for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "trajets : suppression" on public.trips for delete to authenticated using ((select auth.uid()) = user_id);

-- Personne d'anonyme n'a accès aux données.
revoke all on public.profiles, public.favorites, public.trips from anon;

-- ---------------------------------------------------------------------------
-- 3. Création automatique du profil à l'inscription
--    (le prénom saisi est transmis par l'appli dans les métadonnées du compte)
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, first_name)
  values (new.id, left(coalesce(new.raw_user_meta_data ->> 'first_name', ''), 60))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- 4. Suppression de compte (RGPD : droit à l'effacement)
--    Appelable depuis l'appli par un utilisateur connecté : supabase.rpc('delete_my_account').
--    Les profils, favoris et trajets disparaissent avec le compte (on delete cascade).
-- ---------------------------------------------------------------------------
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
