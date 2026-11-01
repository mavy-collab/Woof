-- ============================================================================
--  Woof — envoyer un os à un chien croisé (mode rencontre)
--  À lancer dans Supabase > SQL Editor, APRÈS proximite.sql. Peut être relancé sans risque.
--
--  VIE PRIVÉE : comme pour la proximité, personne ne lit la table `bones` directement. L'expéditeur n'apprend
--  rien de plus ; le destinataire apprend seulement le nom et la race du chien qui lui envoie l'os.
--   * On ne peut envoyer un os qu'à un chien actuellement à portée (100 m au plus), vérifié par le serveur.
--   * Un seul os par chien et par heure ; un os non reçu disparaît au bout de 10 minutes.
-- ============================================================================

create table if not exists public.bones (
  id        bigint generated always as identity primary key,
  from_user uuid        not null references auth.users (id) on delete cascade,
  to_user   uuid        not null references auth.users (id) on delete cascade,
  dog       text        not null,
  companion text        not null,
  sent_at   timestamptz not null default now()
);
create index if not exists bones_to_idx on public.bones (to_user, sent_at);
create index if not exists bones_pair_idx on public.bones (from_user, to_user, sent_at);

alter table public.bones enable row level security;
revoke all on public.bones from anon, authenticated;

-- Envoie un os au chien désigné par son identifiant jetable `p_ref` (celui de ping_nearby).
-- Renvoie true si l'os est parti, false si le chien n'est plus à portée ou a déjà reçu un os de vous.
create or replace function public.send_bone(p_ref text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me     uuid := auth.uid();
  mine   record;
  target record;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  if p_ref is null or char_length(p_ref) <> 32 then
    raise exception 'Données invalides';
  end if;

  select * into mine from public.presence where user_id = me and seen_at > now() - interval '45 seconds';
  if not found then
    return false;
  end if;

  select p.* into target
  from public.presence p
  where p.user_id <> me
    and md5(p.user_id::text || to_char(now() at time zone 'utc', 'YYYY-MM-DD')) = p_ref
    and p.seen_at > now() - interval '45 seconds'
    and 6371000 * 2 * asin(sqrt(
          power(sin(radians(p.lat - mine.lat) / 2), 2)
          + cos(radians(mine.lat)) * cos(radians(p.lat)) * power(sin(radians(p.lng - mine.lng) / 2), 2)
        )) <= 100;
  if not found then
    return false;
  end if;

  if exists (select 1 from public.bones b
             where b.from_user = me and b.to_user = target.user_id and b.sent_at > now() - interval '1 hour') then
    return false;
  end if;

  delete from public.bones where sent_at < now() - interval '1 day';
  insert into public.bones (from_user, to_user, dog, companion)
  values (me, target.user_id, mine.dog_name, mine.companion);
  return true;
end;
$$;

-- Récupère (une seule fois) les os reçus ces 10 dernières minutes.
create or replace function public.take_bones()
returns table (dog text, companion text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  return query
  with taken as (
    delete from public.bones b
    where b.to_user = auth.uid()
    returning b.dog, b.companion, b.sent_at
  )
  select t.dog, t.companion from taken t where t.sent_at > now() - interval '10 minutes' order by t.sent_at limit 5;
end;
$$;

revoke all on function public.send_bone(text) from public, anon;
revoke all on function public.take_bones() from public, anon;
grant execute on function public.send_bone(text) to authenticated;
grant execute on function public.take_bones() to authenticated;
