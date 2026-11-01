-- ============================================================================
--  Woof — « Balades du quartier » : proposer une balade en groupe, et rejoindre celles des environs
--  À lancer dans Supabase > SQL Editor, APRÈS schema.sql, woof_plus.sql et proximite.sql. Peut être relancé.
--
--  VIE PRIVÉE ET SÉCURITÉ :
--   * Les tables ne sont lisibles par PERSONNE directement : tout passe par les fonctions ci-dessous.
--   * Le lieu de rendez-vous est choisi par l'organisateur (un lieu public). La position de celui qui consulte
--     la liste sert à calculer la distance, mais elle n'est JAMAIS enregistrée.
--   * Les autres voient seulement le prénom et le chien de l'organisateur. La liste des participants n'est
--     visible que par ceux qui participent.
--   * Une balade par jour et par personne (5 avec Woof+), 20 participants au plus, 14 jours à l'avance au plus.
--   * Signalement : à 3 signalements différents, la balade disparaît toute seule. Blocage : on ne voit plus
--     les balades de la personne bloquée (et elle ne voit plus les vôtres).
-- ============================================================================

create table if not exists public.group_walks (
  id          uuid primary key default gen_random_uuid(),
  organizer   uuid             not null references auth.users (id) on delete cascade,
  title       text             not null check (char_length(title) between 1 and 60),
  place_name  text             not null check (char_length(place_name) between 1 and 80),
  lat         double precision not null check (lat between -90 and 90),
  lng         double precision not null check (lng between -180 and 180),
  starts_at   timestamptz      not null,
  max_people  integer          not null check (max_people between 2 and 20),
  pace        text             not null check (pace in ('tranquille', 'normale', 'soutenue')),
  cancelled   boolean          not null default false,
  created_at  timestamptz      not null default now()
);
create index if not exists group_walks_time_idx on public.group_walks (starts_at);
create index if not exists group_walks_geo_idx  on public.group_walks (lat, lng);

create table if not exists public.group_walk_members (
  walk_id   uuid        not null references public.group_walks (id) on delete cascade,
  user_id   uuid        not null references auth.users (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (walk_id, user_id)
);
create index if not exists group_walk_members_user_idx on public.group_walk_members (user_id);

create table if not exists public.walk_reports (
  walk_id    uuid        not null references public.group_walks (id) on delete cascade,
  reporter   uuid        not null references auth.users (id) on delete cascade,
  reason     text        not null default '' check (char_length(reason) <= 300),
  created_at timestamptz not null default now(),
  primary key (walk_id, reporter)
);

create table if not exists public.walk_blocks (
  blocker uuid not null references auth.users (id) on delete cascade,
  blocked uuid not null references auth.users (id) on delete cascade,
  primary key (blocker, blocked)
);

alter table public.group_walks        enable row level security;
alter table public.group_walk_members enable row level security;
alter table public.walk_reports       enable row level security;
alter table public.walk_blocks        enable row level security;
revoke all on public.group_walks, public.group_walk_members, public.walk_reports, public.walk_blocks
  from anon, authenticated;

-- Propose une balade. Renvoie son identifiant. L'organisateur y participe d'office.
create or replace function public.create_walk(
  p_title text, p_place text, p_lat double precision, p_lng double precision,
  p_starts_at timestamptz, p_max integer, p_pace text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me     uuid := auth.uid();
  new_id uuid;
  daily  integer;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  p_title := btrim(coalesce(p_title, ''));
  p_place := btrim(coalesce(p_place, ''));
  if char_length(p_title) not between 1 and 60 or char_length(p_place) not between 1 and 80
     or p_lat not between -90 and 90 or p_lng not between -180 and 180
     or p_max not between 2 and 20 or p_pace not in ('tranquille', 'normale', 'soutenue')
     or p_starts_at < now() - interval '5 minutes' or p_starts_at > now() + interval '14 days' then
    raise exception 'Données invalides';
  end if;

  daily := case when public.is_plus_user(me) then 5 else 1 end;
  if (select count(*) from public.group_walks w where w.organizer = me and w.created_at > now() - interval '24 hours')
       >= daily then
    raise exception 'Limite atteinte : % balade(s) proposée(s) par jour.', daily;
  end if;

  delete from public.group_walks where starts_at < now() - interval '2 days';

  insert into public.group_walks (organizer, title, place_name, lat, lng, starts_at, max_people, pace)
  values (me, p_title, p_place, p_lat, p_lng, p_starts_at, p_max, p_pace)
  returning id into new_id;
  insert into public.group_walk_members (walk_id, user_id) values (new_id, me);
  return new_id;
end;
$$;

-- Les balades proches de moi (rayon de 1 à 25 km), à venir ou commencées depuis moins d'une heure.
create or replace function public.nearby_walks(p_lat double precision, p_lng double precision, p_km integer)
returns table (
  id uuid, title text, place_name text, lat double precision, lng double precision,
  starts_at timestamptz, max_people integer, pace text,
  organizer_name text, organizer_companion text,
  joined integer, mine boolean, is_organizer boolean, distance_m integer
)
-- (place_name, lat, lng, starts_at, distance_m peuvent être vides : voir le masquage ci-dessous)
language sql
stable
security definer
set search_path = ''
as $$
  -- Ce que voit quelqu'un qui ne participe pas (le masquage est fait ICI, pas dans l'appli) :
  --  * balade complète : rien du tout, seulement « bouclée » (titre vide, ni lieu, ni heure, ni organisateur) ;
  --  * balade avec des places : titre, heure, allure, places, mais ni le lieu exact ni ses coordonnées ;
  --    la distance est arrondie à 500 m. Le lieu précis n'est donné qu'à ceux qui ont rejoint la balade.
  select s.id,
         case when s.closed then '' else s.title end,
         case when s.mine then s.place_name end,
         case when s.mine then s.lat end,
         case when s.mine then s.lng end,
         case when s.closed then null else s.starts_at end,
         s.max_people,
         case when s.closed then '' else s.pace end,
         case when s.closed then '' else s.organizer_name end,
         case when s.closed then 'Milo' else s.organizer_companion end,
         s.joined, s.mine, s.is_organizer,
         case when s.mine then s.distance_m
              when s.closed then null
              else (round(s.distance_m / 500.0) * 500)::integer end
  from (
    select w.id, w.title, w.place_name, w.lat, w.lng, w.starts_at, w.max_people, w.pace,
           coalesce(nullif(pr.first_name, ''), 'Un marcheur') as organizer_name,
           coalesce(pr.companion, 'Milo') as organizer_companion,
           (select count(*)::integer from public.group_walk_members m where m.walk_id = w.id) as joined,
           exists (select 1 from public.group_walk_members m where m.walk_id = w.id and m.user_id = auth.uid()) as mine,
           (w.organizer = auth.uid()) as is_organizer,
           ((select count(*) from public.group_walk_members m where m.walk_id = w.id) >= w.max_people
             and not exists (select 1 from public.group_walk_members m
                             where m.walk_id = w.id and m.user_id = auth.uid())) as closed,
           (6371000 * 2 * asin(sqrt(
              power(sin(radians(w.lat - p_lat) / 2), 2)
              + cos(radians(p_lat)) * cos(radians(w.lat)) * power(sin(radians(w.lng - p_lng) / 2), 2)
           )))::integer as distance_m
    from public.group_walks w
    left join public.profiles pr on pr.id = w.organizer
    where auth.uid() is not null
      and p_km between 1 and 25
      and p_lat between -90 and 90 and p_lng between -180 and 180
      and not w.cancelled
      and w.starts_at > now() - interval '1 hour'
      and w.lat between p_lat - p_km / 111.0 and p_lat + p_km / 111.0
      and w.lng between p_lng - p_km / (111.0 * greatest(cos(radians(p_lat)), 0.2))
                    and p_lng + p_km / (111.0 * greatest(cos(radians(p_lat)), 0.2))
      and not exists (
        select 1 from public.walk_blocks b
        where (b.blocker = auth.uid() and b.blocked = w.organizer)
           or (b.blocker = w.organizer and b.blocked = auth.uid()))
  ) s
  where s.distance_m <= p_km * 1000
  order by s.starts_at
  limit 40;
$$;

-- Rejoint une balade. false : complète, annulée, passée, ou plus visible pour moi.
create or replace function public.join_walk(p_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  w  public.group_walks;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  select * into w from public.group_walks where id = p_id for update;
  if not found or w.cancelled or w.starts_at < now() - interval '1 hour' then
    return false;
  end if;
  if exists (select 1 from public.walk_blocks b
             where (b.blocker = me and b.blocked = w.organizer) or (b.blocker = w.organizer and b.blocked = me)) then
    return false;
  end if;
  if exists (select 1 from public.group_walk_members m where m.walk_id = p_id and m.user_id = me) then
    return true;
  end if;
  if (select count(*) from public.group_walk_members m where m.walk_id = p_id) >= w.max_people then
    return false;
  end if;
  insert into public.group_walk_members (walk_id, user_id) values (p_id, me);
  return true;
end;
$$;

-- Quitte une balade. L'organisateur, lui, l'annule.
create or replace function public.leave_walk(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  if exists (select 1 from public.group_walks w where w.id = p_id and w.organizer = auth.uid()) then
    raise exception 'Vous organisez cette balade : annulez-la plutôt.';
  end if;
  delete from public.group_walk_members where walk_id = p_id and user_id = auth.uid();
end;
$$;

create or replace function public.cancel_walk(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  update public.group_walks set cancelled = true where id = p_id and organizer = auth.uid();
end;
$$;

-- Les participants d'une balade : visible seulement pour ceux qui y participent.
create or replace function public.walk_members(p_id uuid)
returns table (name text, companion text, is_organizer boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(nullif(pr.first_name, ''), 'Un marcheur'), coalesce(pr.companion, 'Milo'), (w.organizer = m.user_id)
  from public.group_walk_members m
  join public.group_walks w on w.id = m.walk_id
  left join public.profiles pr on pr.id = m.user_id
  where m.walk_id = p_id
    and exists (select 1 from public.group_walk_members me where me.walk_id = p_id and me.user_id = auth.uid())
  order by (w.organizer = m.user_id) desc, m.joined_at;
$$;

-- Signale une balade. À 3 signalements différents, elle disparaît.
create or replace function public.report_walk(p_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  insert into public.walk_reports (walk_id, reporter, reason)
  values (p_id, auth.uid(), left(coalesce(p_reason, ''), 300))
  on conflict do nothing;
  if (select count(*) from public.walk_reports r where r.walk_id = p_id) >= 3 then
    update public.group_walks set cancelled = true where id = p_id;
  end if;
end;
$$;

-- Bloque l'organisateur d'une balade : ses balades disparaissent de ma liste, et les miennes de la sienne.
create or replace function public.block_walk_organizer(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  insert into public.walk_blocks (blocker, blocked)
  select auth.uid(), w.organizer from public.group_walks w
  where w.id = p_id and w.organizer <> auth.uid()
  on conflict do nothing;
  delete from public.group_walk_members m
  using public.group_walks w
  where m.walk_id = w.id and m.user_id = auth.uid() and w.organizer in (select blocked from public.walk_blocks where blocker = auth.uid());
end;
$$;

revoke all on function public.create_walk(text, text, double precision, double precision, timestamptz, integer, text) from public, anon;
revoke all on function public.nearby_walks(double precision, double precision, integer) from public, anon;
revoke all on function public.join_walk(uuid) from public, anon;
revoke all on function public.leave_walk(uuid) from public, anon;
revoke all on function public.cancel_walk(uuid) from public, anon;
revoke all on function public.walk_members(uuid) from public, anon;
revoke all on function public.report_walk(uuid, text) from public, anon;
revoke all on function public.block_walk_organizer(uuid) from public, anon;
grant execute on function public.create_walk(text, text, double precision, double precision, timestamptz, integer, text) to authenticated;
grant execute on function public.nearby_walks(double precision, double precision, integer) to authenticated;
grant execute on function public.join_walk(uuid) to authenticated;
grant execute on function public.leave_walk(uuid) to authenticated;
grant execute on function public.cancel_walk(uuid) to authenticated;
grant execute on function public.walk_members(uuid) to authenticated;
grant execute on function public.report_walk(uuid, text) to authenticated;
grant execute on function public.block_walk_organizer(uuid) to authenticated;
