-- ============================================================================
--  Woof — vidéos de balade (enregistrement visuel du chemin)
--  À coller UNE FOIS dans : Supabase → SQL Editor → New query → Run.
--  Peut être relancé sans risque.
--
--  PRIVÉ : chaque utilisateur ne voit et ne supprime que SES vidéos. Aucun accès anonyme.
--  Ne rendez rien public avant d'avoir mis en place : floutage des visages et plaques,
--  consentement explicite, signalement et retrait (droit à l'image / protection des données).
--  Les vidéos sont enregistrées SANS SON.
-- ============================================================================

-- 1. Table : une ligne par morceau de vidéo (≈ 30 s), avec le trajet GPS parcouru pendant ce morceau.
create table if not exists public.capture_videos (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  trip_id      uuid        not null,
  seq          integer     not null check (seq between 0 and 9999),
  place_name   text        not null default '' check (char_length(place_name) <= 120),
  started_at   timestamptz not null,
  duration_ms  integer     not null check (duration_ms between 0 and 600000),
  -- Liste de points [millisecondes depuis le début du morceau, latitude, longitude, direction].
  track        jsonb       not null default '[]'::jsonb
                 check (jsonb_typeof(track) = 'array' and jsonb_array_length(track) <= 600),
  storage_path text        not null check (char_length(storage_path) <= 300),
  created_at   timestamptz not null default now(),
  unique (trip_id, seq)
);

create index if not exists capture_videos_user_idx on public.capture_videos (user_id, started_at desc);

alter table public.capture_videos enable row level security;

drop policy if exists "videos : lecture"      on public.capture_videos;
drop policy if exists "videos : création"     on public.capture_videos;
drop policy if exists "videos : modification" on public.capture_videos;
drop policy if exists "videos : suppression"  on public.capture_videos;
create policy "videos : lecture"      on public.capture_videos for select to authenticated using ((select auth.uid()) = user_id);
create policy "videos : création"     on public.capture_videos for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "videos : modification" on public.capture_videos for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "videos : suppression"  on public.capture_videos for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.capture_videos from anon;

-- 2. Stockage : bucket PRIVÉ, 50 Mo maximum par fichier (limite de l'offre gratuite), MP4 seulement.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('route-videos', 'route-videos', false, 52428800, array['video/mp4'])
on conflict (id) do update
  set public = false, file_size_limit = 52428800, allowed_mime_types = array['video/mp4'];

-- Chaque utilisateur n'accède qu'au dossier portant son identifiant : <user_id>/<trip_id>/seg_0000.mp4
drop policy if exists "route-videos : lecture"      on storage.objects;
drop policy if exists "route-videos : envoi"        on storage.objects;
drop policy if exists "route-videos : modification" on storage.objects;
drop policy if exists "route-videos : suppression"  on storage.objects;
create policy "route-videos : lecture" on storage.objects for select to authenticated
  using (bucket_id = 'route-videos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "route-videos : envoi" on storage.objects for insert to authenticated
  with check (bucket_id = 'route-videos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "route-videos : modification" on storage.objects for update to authenticated
  using (bucket_id = 'route-videos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'route-videos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "route-videos : suppression" on storage.objects for delete to authenticated
  using (bucket_id = 'route-videos' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- ATTENTION : supprimer un compte (delete_my_account) efface les lignes de capture_videos mais PAS les
-- fichiers du bucket. Avant publication, supprimer aussi les fichiers (API Storage) à la suppression de compte.

-- (Facultatif) Nettoyage de l'ancien enregistrement en photos, devenu inutile :
--   drop table if exists public.capture_photos;
--   -- puis vider et supprimer le bucket « route-photos » depuis Storage dans le tableau de bord.
