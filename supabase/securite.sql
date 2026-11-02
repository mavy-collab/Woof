-- ============================================================================
--  Woof — durcissement du mode rencontre (audit de sécurité du serveur)
--  À lancer dans Supabase > SQL Editor, APRÈS proximite.sql, balades.sql et messages.sql. Peut être relancé sans risque.
--
--  Ce que cela corrige dans ping_nearby (le mode rencontre) :
--   1. La limite « un appel toutes les 3 secondes » se contournait en coupant puis rallumant le mode (couper
--      efface la ligne de présence, donc plus rien ne rappelait le dernier appel). L'heure du dernier appel est
--      maintenant gardée à part, SANS aucune position : couper le mode n'y change rien.
--   2. Une personne bloquée (discussion ou balades) continuait d'apparaître comme « chien croisé ». Elle n'apparaît
--      plus, et vous non plus pour elle.
--   3. Le nom montré aux autres venait de l'appli (donc modifiable par un tricheur, qui pouvait se faire passer pour
--      quelqu'un d'autre). Il vient maintenant du profil enregistré sur le serveur ; l'appli ne sert que de
--      secours si le prénom du profil est vide.
-- ============================================================================

-- L'heure du dernier appel de chaque compte (aucune position ici). Inaccessible directement.
create table if not exists public.ping_log (
  user_id uuid primary key references auth.users (id) on delete cascade,
  last_at timestamptz not null default now()
);
alter table public.ping_log enable row level security;
revoke all on public.ping_log from anon, authenticated;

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
  me    uuid := auth.uid();
  last  timestamptz;
  rad   integer := 50;
  shown text;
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

  -- Limite d'appels : un toutes les 3 secondes et par compte (même si le mode est coupé puis rallumé).
  select l.last_at into last from public.ping_log l where l.user_id = me;
  if last is not null and last > now() - interval '3 seconds' then
    return;
  end if;
  delete from public.ping_log where last_at < now() - interval '1 hour';
  insert into public.ping_log (user_id, last_at) values (me, now())
  on conflict (user_id) do update set last_at = excluded.last_at;

  -- Le nom montré aux autres : le prénom du profil, à défaut celui envoyé par l'appli.
  select coalesce(nullif(left(btrim(pr.first_name), 30), ''), p_dog) into shown
  from (select 1) x left join public.profiles pr on pr.id = me;

  -- Ménage : on oublie les positions anciennes.
  delete from public.presence where seen_at < now() - interval '10 minutes';

  insert into public.presence (user_id, dog_name, companion, lat, lng, seen_at)
  values (me, shown, p_companion, p_lat, p_lng, now())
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
    -- Les personnes bloquées (discussion ou balades), dans un sens comme dans l'autre, n'apparaissent pas.
    and not exists (select 1 from public.chat_blocks b
                    where (b.blocker = me and b.blocked = p.user_id) or (b.blocker = p.user_id and b.blocked = me))
    and not exists (select 1 from public.walk_blocks b
                    where (b.blocker = me and b.blocked = p.user_id) or (b.blocker = p.user_id and b.blocked = me))
  order by p.seen_at desc
  limit 3;
end;
$$;

revoke all on function public.ping_nearby(double precision, double precision, text, text, integer) from public, anon;
grant execute on function public.ping_nearby(double precision, double precision, text, text, integer) to authenticated;
