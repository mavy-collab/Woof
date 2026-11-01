-- ============================================================================
--  Woof — les 50 compagnons (3 gratuits + 47 pour Woof+)
--  À lancer dans Supabase > SQL Editor, APRÈS schema.sql, woof_plus.sql et proximite.sql.
--  Les noms doivent rester identiques à ceux de lib/state.dart.
-- ============================================================================

create or replace function public.valid_companion(p text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p in ('Milo', 'Luna', 'Oscar', 'Nougat', 'Réglisse', 'Cannelle', 'Biscotte', 'Pistache', 'Praline', 'Caramel', 'Truffe', 'Ébène', 'Charbon', 'Nuage', 'Neige', 'Flocon', 'Cacao', 'Noisette', 'Châtaigne', 'Moka', 'Café', 'Miel', 'Safran', 'Paprika', 'Gingembre', 'Ambre', 'Sésame', 'Cookie', 'Brioche', 'Poivre', 'Cendre', 'Orage', 'Brume', 'Étoile', 'Olive', 'Fauve', 'Cuivre', 'Rubis', 'Sable', 'Dune', 'Marron', 'Taupe', 'Perle', 'Ivoire', 'Coco', 'Muscade', 'Cardamome', 'Chocolat', 'Ardoise', 'Rousseur');
$$;

create or replace function public.premium_companion(p text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p in ('Nougat', 'Réglisse', 'Cannelle', 'Biscotte', 'Pistache', 'Praline', 'Caramel', 'Truffe', 'Ébène', 'Charbon', 'Nuage', 'Neige', 'Flocon', 'Cacao', 'Noisette', 'Châtaigne', 'Moka', 'Café', 'Miel', 'Safran', 'Paprika', 'Gingembre', 'Ambre', 'Sésame', 'Cookie', 'Brioche', 'Poivre', 'Cendre', 'Orage', 'Brume', 'Étoile', 'Olive', 'Fauve', 'Cuivre', 'Rubis', 'Sable', 'Dune', 'Marron', 'Taupe', 'Perle', 'Ivoire', 'Coco', 'Muscade', 'Cardamome', 'Chocolat', 'Ardoise', 'Rousseur');
$$;

alter table public.profiles drop constraint if exists profiles_companion_check;
alter table public.profiles add constraint profiles_companion_check
  check (public.valid_companion(companion));

do $$
begin
  if to_regclass('public.presence') is not null then
    alter table public.presence drop constraint if exists presence_companion_check;
    alter table public.presence add constraint presence_companion_check
      check (public.valid_companion(companion));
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
  if public.premium_companion(new.companion) and not public.is_plus_user(new.id) then
    raise exception 'Ce compagnon est réservé aux abonnés Woof+';
  end if;
  return new;
end;
$$;
