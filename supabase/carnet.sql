-- ============================================================================
--  Woof — le carnet de rencontres, gardé sur le compte
--  À lancer dans Supabase > SQL Editor, APRÈS chiens.sql (il utilise valid_companion). Peut être relancé sans risque.
--
--  Le carnet note chaque interaction de l'utilisateur : chien croisé, os envoyé, os reçu. Il est rattaché au compte,
--  donc il survit à la déconnexion, au changement de téléphone et à la réinstallation de l'appli.
--
--  VIE PRIVÉE ET INTÉGRITÉ
--   * Personne ne lit la table `journal` directement : seulement ses propres lignes, par `my_journal()`.
--   * Il n'existe AUCUNE fonction pour modifier ou supprimer une ligne : le carnet est inchangeable. Seule la
--     suppression du compte (delete_my_account) l'efface, avec le reste des données, par « on delete cascade ».
--   * On n'y note que le prénom de l'autre personne, la couleur de son chien, le quartier et la date : jamais un point précis.
-- ============================================================================

create table if not exists public.journal (
  id              bigint generated always as identity primary key,
  user_id         uuid        not null references auth.users (id) on delete cascade,
  kind            text        not null check (kind in ('meeting', 'bone_sent', 'bone_received')),
  other_name      text        not null check (char_length(other_name) between 1 and 30),
  other_companion text        not null,
  place           text        not null default '' check (char_length(place) <= 80),
  happened_at     timestamptz not null,
  created_at      timestamptz not null default now(),
  -- Renvoyer deux fois la même ligne (reprise après une coupure de réseau) ne la double pas.
  unique (user_id, kind, other_name, other_companion, happened_at)
);
create index if not exists journal_user_idx on public.journal (user_id, happened_at desc);

alter table public.journal enable row level security;
revoke all on public.journal from anon, authenticated;

-- Ajoute une ligne au carnet de l'utilisateur connecté.
create or replace function public.log_interaction(
  p_kind text, p_name text, p_companion text, p_place text, p_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  if p_kind is null or p_kind not in ('meeting', 'bone_sent', 'bone_received')
     or p_name is null or char_length(btrim(p_name)) not between 1 and 30
     or not public.valid_companion(p_companion)
     or char_length(coalesce(p_place, '')) > 80
     or p_at is null or p_at > now() + interval '5 minutes' or p_at < now() - interval '2 years' then
    raise exception 'Données invalides';
  end if;
  -- Garde-fou contre les abus : 500 lignes par heure au plus.
  if (select count(*) from public.journal j where j.user_id = me and j.created_at > now() - interval '1 hour') >= 500 then
    raise exception 'Limite atteinte';
  end if;
  insert into public.journal (user_id, kind, other_name, other_companion, place, happened_at)
  values (me, p_kind, btrim(p_name), p_companion, coalesce(p_place, ''), p_at)
  on conflict do nothing;
end;
$$;

-- Les 1000 lignes les plus récentes du carnet de l'utilisateur connecté.
create or replace function public.my_journal()
returns table (kind text, other_name text, other_companion text, place text, happened_at timestamptz)
language sql
security definer
set search_path = ''
stable
as $$
  select j.kind, j.other_name, j.other_companion, j.place, j.happened_at
  from public.journal j
  where j.user_id = auth.uid()
  order by j.happened_at desc
  limit 1000;
$$;

revoke all on function public.log_interaction(text, text, text, text, timestamptz) from public, anon;
revoke all on function public.my_journal() from public, anon;
grant execute on function public.log_interaction(text, text, text, text, timestamptz) to authenticated;
grant execute on function public.my_journal() to authenticated;
