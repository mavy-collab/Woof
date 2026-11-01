-- ============================================================================
--  Woof — offre « Woof+ » : abonnements, limite de vidéo gratuite, compagnons réservés
--  À coller UNE FOIS dans : Supabase → SQL Editor → New query → Run.
--  À lancer APRÈS schema.sql et capture_video.sql. Peut être relancé sans risque.
--
--  Les limites sont appliquées ICI, sur le serveur : l'appli ne fait que les annoncer. Un utilisateur qui
--  modifierait l'appli ne pourrait donc pas contourner la limite de vidéo ni prendre un compagnon réservé.
--
--  Les abonnements ne sont PAS modifiables depuis l'appli : seul l'administrateur (SQL Editor) ou, plus tard,
--  le serveur qui vérifie les paiements Google Play, peut passer un compte en Woof+.
-- ============================================================================

-- 1. Table des abonnements. Un compte sans ligne est gratuit.
create table if not exists public.subscriptions (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  plan       text        not null default 'free' check (plan in ('free', 'plus')),
  plus_until timestamptz,                      -- fin de l'abonnement ; vide = sans fin (offert, test)
  updated_at timestamptz not null default now()
);

alter table public.subscriptions enable row level security;
revoke all on public.subscriptions from anon, authenticated;
grant select on public.subscriptions to authenticated;

drop policy if exists "abonnement : lecture" on public.subscriptions;
create policy "abonnement : lecture" on public.subscriptions for select to authenticated
  using ((select auth.uid()) = user_id);
-- Volontairement AUCUNE règle d'écriture : personne ne peut se donner Woof+ depuis l'appli.

-- 2. Fonctions utilisées par l'appli et par les règles ci-dessous.
create or replace function public.is_plus_user(uid uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.subscriptions s
    where s.user_id = uid and s.plan = 'plus' and (s.plus_until is null or s.plus_until > now())
  );
$$;

create or replace function public.is_plus()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_plus_user(auth.uid());
$$;

-- Mon offre : « plus » ou « free », et la date de fin éventuelle.
create or replace function public.my_plan()
returns table (plan text, plus_until timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select case when public.is_plus_user(auth.uid()) then 'plus' else 'free' end,
         (select s.plus_until from public.subscriptions s where s.user_id = auth.uid());
$$;

-- Secondes de vidéo que j'ai sauvegardées en ligne depuis le début du mois.
create or replace function public.my_video_usage_seconds()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(v.duration_ms) / 1000, 0)::integer
  from public.capture_videos v
  where v.user_id = auth.uid() and v.started_at >= date_trunc('month', now());
$$;

revoke all on function public.is_plus_user(uuid) from public, anon;
revoke all on function public.is_plus(), public.my_plan(), public.my_video_usage_seconds() from public, anon;
grant execute on function public.is_plus_user(uuid) to authenticated;
grant execute on function public.is_plus(), public.my_plan(), public.my_video_usage_seconds() to authenticated;

-- 3. Limite de vidéo gratuite : 600 secondes (10 minutes) par mois, comme PlanService.freeVideoSeconds dans l'appli.
--    Une fois la limite atteinte, le serveur refuse l'envoi de nouveaux morceaux. Les vidéos déjà envoyées restent.
drop policy if exists "route-videos : envoi" on storage.objects;
create policy "route-videos : envoi" on storage.objects for insert to authenticated
  with check (
    bucket_id = 'route-videos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (public.is_plus() or public.my_video_usage_seconds() < 600)
  );

-- 4. Compagnons réservés à Woof+ : Nougat, Réglisse, Cannelle.
alter table public.profiles drop constraint if exists profiles_companion_check;
alter table public.profiles add constraint profiles_companion_check
  check (companion in ('Milo', 'Luna', 'Oscar', 'Nougat', 'Réglisse', 'Cannelle'));

-- Le « mode rencontre » (proximite.sql) doit aussi accepter ces noms, si sa table existe déjà.
do $$
begin
  if to_regclass('public.presence') is not null then
    alter table public.presence drop constraint if exists presence_companion_check;
    alter table public.presence add constraint presence_companion_check
      check (companion in ('Milo', 'Luna', 'Oscar', 'Nougat', 'Réglisse', 'Cannelle'));
  end if;
end
$$;

create or replace function public.guard_premium_companion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.companion in ('Nougat', 'Réglisse', 'Cannelle') and not public.is_plus_user(new.id) then
    raise exception 'Ce compagnon est réservé aux abonnés Woof+';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_premium_guard on public.profiles;
create trigger profiles_premium_guard
  before insert or update of companion on public.profiles
  for each row execute function public.guard_premium_companion();

-- ============================================================================
--  POUR ESSAYER : passer un compte en Woof+ (remplacez l'adresse e-mail)
-- ============================================================================
--   insert into public.subscriptions (user_id, plan, plus_until)
--   select id, 'plus', now() + interval '30 days' from auth.users where email = 'vous@exemple.fr'
--   on conflict (user_id) do update
--     set plan = 'plus', plus_until = excluded.plus_until, updated_at = now();
--
--  Pour le repasser en gratuit :
--   update public.subscriptions set plan = 'free', updated_at = now()
--   where user_id = (select id from auth.users where email = 'vous@exemple.fr');
