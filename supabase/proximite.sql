-- ============================================================================
--  Woof — « mode rencontre » : être prévenu quand un autre chien est à moins de 50 m (25 à 100 m avec Woof+)
--  À coller UNE FOIS dans : Supabase → SQL Editor → New query → Run.
--  Peut être relancé sans risque.
--
--  VIE PRIVÉE — principes de cette conception :
--   * La table `presence` n'est lisible par PERSONNE (ni l'appli, ni les autres utilisateurs) : tout passe
--     par les deux fonctions ci-dessous, qui ne renvoient jamais de position ni d'identité.
--   * Un utilisateur qui en croise un autre apprend seulement le NOM du chien et sa couleur (Milo, Luna, Oscar),
--     plus un identifiant jetable valable un jour, pour ne pas le prévenir dix fois de suite.
--   * Les positions sont effacées après 10 minutes sans nouvelle, et tout de suite quand le mode est coupé.
--   * Les appels sont limités (un toutes les 3 secondes par compte) pour gêner ceux qui tricheraient
--     sur leur position afin de repérer quelqu'un.
-- ============================================================================

-- 1. Table : la dernière position connue de chaque utilisateur actif. Inaccessible directement.
create table if not exists public.presence (
  user_id   uuid primary key references auth.users (id) on delete cascade,
  dog_name  text             not null check (char_length(dog_name) between 1 and 30),
  companion text             not null check (companion in ('Milo', 'Luna', 'Oscar', 'Nougat', 'Réglisse', 'Cannelle')),
  lat       double precision not null check (lat between -90 and 90),
  lng       double precision not null check (lng between -180 and 180),
  seen_at   timestamptz      not null default now()
);

create index if not exists presence_seen_idx on public.presence (seen_at);
create index if not exists presence_geo_idx  on public.presence (lat, lng);

alter table public.presence enable row level security;
-- Aucune règle (policy) : personne ne peut lire ni écrire cette table directement.
revoke all on public.presence from anon, authenticated;

-- 2. Annonce ma position et récupère les chiens proches (3 au maximum). Rayon : 50 m ; 25 ou 100 m pour Woof+.
-- L'ancienne version (4 paramètres) est retirée : elle n'a pas de rayon réglable.
drop function if exists public.ping_nearby(double precision, double precision, text, text);

create or replace function public.ping_nearby(
  p_lat       double precision,
  p_lng       double precision,
  p_dog       text,
  p_companion text,
  p_radius    integer default 50
)
returns table (ref text, other_dog text, other_companion text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me   uuid := auth.uid();
  last timestamptz;
  rad  integer := 50;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  if p_lat not between -90 and 90 or p_lng not between -180 and 180
     or not public.valid_companion(p_companion)
     or char_length(coalesce(p_dog, '')) not between 1 and 30 then
    raise exception 'Données invalides';
  end if;

  -- Rayon : seuls les abonnés Woof+ peuvent choisir 25 m ou 100 m ; les autres restent à 50 m.
  if p_radius in (25, 100) and public.is_plus_user(me) then
    rad := p_radius;
  end if;

  -- Limite d'appels : un toutes les 3 secondes et par compte.
  select seen_at into last from public.presence where user_id = me;
  if last is not null and last > now() - interval '3 seconds' then
    return;
  end if;

  -- Ménage : on oublie les positions anciennes.
  delete from public.presence where seen_at < now() - interval '10 minutes';

  insert into public.presence (user_id, dog_name, companion, lat, lng, seen_at)
  values (me, p_dog, p_companion, p_lat, p_lng, now())
  on conflict (user_id) do update
    set dog_name = excluded.dog_name, companion = excluded.companion,
        lat = excluded.lat, lng = excluded.lng, seen_at = excluded.seen_at;

  return query
  select md5(p.user_id::text || to_char(now() at time zone 'utc', 'YYYY-MM-DD')) as ref,
         p.dog_name  as other_dog,
         p.companion as other_companion
  from public.presence p
  where p.user_id <> me
    and p.seen_at > now() - interval '45 seconds'
    -- Pré-filtre rapide (≈ 110 m), puis distance exacte (formule de haversine) ≤ rayon.
    and p.lat between p_lat - 0.001 and p_lat + 0.001
    and p.lng between p_lng - 0.001 / greatest(cos(radians(p_lat)), 0.2)
                  and p_lng + 0.001 / greatest(cos(radians(p_lat)), 0.2)
    and 6371000 * 2 * asin(sqrt(
          power(sin(radians(p.lat - p_lat) / 2), 2)
          + cos(radians(p_lat)) * cos(radians(p.lat)) * power(sin(radians(p.lng - p_lng) / 2), 2)
        )) <= rad
  order by p.seen_at desc
  limit 3;
end;
$$;

-- 3. Coupe ma présence : appelée quand je désactive le mode ou quand l'appli passe en arrière-plan.
create or replace function public.stop_presence()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  delete from public.presence where user_id = auth.uid();
end;
$$;

revoke all on function public.ping_nearby(double precision, double precision, text, text, integer) from public, anon;
revoke all on function public.stop_presence() from public, anon;
grant execute on function public.ping_nearby(double precision, double precision, text, text, integer) to authenticated;
grant execute on function public.stop_presence() to authenticated;
