-- ============================================================================
--  Woof — suppression complète du compte par l'utilisateur lui-même
--  À lancer dans Supabase > SQL Editor. Peut être relancé sans risque.
--
--  Supprimer la ligne de `auth.users` efface en cascade TOUT ce qui appartient à la personne : profil, favoris,
--  balades terminées, présence (mode rencontre), os, carnet, discussions (les conversations dont elle fait partie
--  disparaissent avec leurs messages), offre Woof+, balades proposées ou rejointes, signalements et blocages. Chaque table du projet est liée à `auth.users` avec « on delete cascade ».
--  (Les fichiers vidéo éventuels du stockage sont retirés par l'application avant l'appel : Supabase interdit de
--  les supprimer en SQL.)
-- ============================================================================

create or replace function public.delete_my_account()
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
  delete from auth.users where id = me;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
