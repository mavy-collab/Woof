-- ============================================================================
--  Woof — le message qui accompagne un os, et l'espace discussion
--  À lancer dans Supabase > SQL Editor, APRÈS os.sql (et après chiens.sql). Peut être relancé sans risque,
--  mais ne relancez PAS os.sql ensuite : il recréerait l'ancienne version de send_bone.
--
--  RÈGLES
--   * Une discussion ne s'ouvre que par un os : quand vous envoyez un os, une conversation naît entre vous deux
--     (le message facultatif de l'os en est le premier message). Pas d'os, pas de discussion.
--   * Texte seulement : 500 caractères au plus par message, pas de photo ni de lien préparé.
--   * Anti-harcèlement : on ne peut pas écrire plus de 3 messages d'affilée sans réponse de l'autre, ni plus de
--     15 messages par minute.
--   * Signaler (la conversation est conservée pour examen) ou bloquer coupe la conversation pour de bon.
--   * Les messages de plus de 90 jours sont effacés. La suppression d'un compte efface ses conversations.
--
--  VIE PRIVÉE : personne ne lit les tables directement ; chacun ne lit que ses propres conversations, par les
--  fonctions ci-dessous. Les identifiants des personnes ne sortent jamais du serveur : on n'y voit que le prénom
--  et le compagnon (comme pour l'os).
-- ============================================================================

create table if not exists public.conversations (
  id         uuid        primary key default gen_random_uuid(),
  user_a     uuid        not null references auth.users (id) on delete cascade,
  user_b     uuid        not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  check (user_a < user_b),
  unique (user_a, user_b)
);

create table if not exists public.chat_messages (
  id      bigint      generated always as identity primary key,
  conv_id uuid        not null references public.conversations (id) on delete cascade,
  sender  uuid        not null references auth.users (id) on delete cascade,
  body    text        not null check (char_length(body) between 1 and 500),
  sent_at timestamptz not null default now()
);
create index if not exists chat_messages_conv_idx on public.chat_messages (conv_id, id);
create index if not exists chat_messages_sent_idx on public.chat_messages (sent_at);
create index if not exists chat_messages_sender_idx on public.chat_messages (sender, sent_at);

create table if not exists public.chat_reads (
  conv_id uuid   not null references public.conversations (id) on delete cascade,
  user_id uuid   not null references auth.users (id) on delete cascade,
  upto    bigint not null default 0,
  primary key (conv_id, user_id)
);

create table if not exists public.chat_blocks (
  blocker uuid not null references auth.users (id) on delete cascade,
  blocked uuid not null references auth.users (id) on delete cascade,
  primary key (blocker, blocked)
);

create table if not exists public.chat_reports (
  reporter   uuid        not null references auth.users (id) on delete cascade,
  conv_id    uuid        not null references public.conversations (id) on delete cascade,
  reported   uuid        not null references auth.users (id) on delete cascade,
  reason     text        not null default '' check (char_length(reason) <= 200),
  created_at timestamptz not null default now(),
  primary key (reporter, conv_id)
);

alter table public.conversations enable row level security;
alter table public.chat_messages enable row level security;
alter table public.chat_reads    enable row level security;
alter table public.chat_blocks   enable row level security;
alter table public.chat_reports  enable row level security;
revoke all on public.conversations, public.chat_messages, public.chat_reads, public.chat_blocks, public.chat_reports
  from anon, authenticated;

-- Interne (jamais appelée par l'appli) : ajoute un message à une conversation dont [p_me] fait partie.
create or replace function public._chat_post(p_conv uuid, p_me uuid, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  conv  record;
  other uuid;
  body  text := btrim(coalesce(p_body, ''));
  last_other bigint;
begin
  if char_length(body) not between 1 and 500 then
    raise exception 'Données invalides';
  end if;
  select * into conv from public.conversations c where c.id = p_conv and p_me in (c.user_a, c.user_b);
  if not found then
    raise exception 'Chat: Cette conversation n’existe plus.';
  end if;
  other := case when conv.user_a = p_me then conv.user_b else conv.user_a end;
  if exists (select 1 from public.chat_blocks b
             where (b.blocker = p_me and b.blocked = other) or (b.blocker = other and b.blocked = p_me)) then
    raise exception 'Chat: Cette conversation n’est plus disponible.';
  end if;
  -- Pas plus de 3 messages d'affilée tant que l'autre n'a pas répondu.
  select coalesce(max(m.id), 0) into last_other from public.chat_messages m where m.conv_id = p_conv and m.sender = other;
  if (select count(*) from public.chat_messages m where m.conv_id = p_conv and m.sender = p_me and m.id > last_other) >= 3 then
    raise exception 'Chat: Attendez sa réponse avant d’écrire encore.';
  end if;
  if (select count(*) from public.chat_messages m where m.sender = p_me and m.sent_at > now() - interval '1 minute') >= 15 then
    raise exception 'Chat: Trop de messages d’un coup. Patientez une minute.';
  end if;
  delete from public.chat_messages where sent_at < now() - interval '90 days';
  insert into public.chat_messages (conv_id, sender, body) values (p_conv, p_me, body);
end;
$$;

-- Envoie un os (comme avant), avec un message facultatif, et ouvre la conversation avec ce chien.
-- Renvoie true si l'os est parti, false si le chien n'est plus à portée, a déjà reçu un os de vous, ou n'est
-- pas joignable (blocage).
drop function if exists public.send_bone(text);
create or replace function public.send_bone(p_ref text, p_note text default '')
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me     uuid := auth.uid();
  mine   record;
  target record;
  conv   uuid;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  if p_ref is null or char_length(p_ref) <> 32 or char_length(coalesce(p_note, '')) > 500 then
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

  if exists (select 1 from public.chat_blocks b
             where (b.blocker = me and b.blocked = target.user_id) or (b.blocker = target.user_id and b.blocked = me)) then
    return false;
  end if;

  if exists (select 1 from public.bones b
             where b.from_user = me and b.to_user = target.user_id and b.sent_at > now() - interval '1 hour') then
    return false;
  end if;

  delete from public.bones where sent_at < now() - interval '1 day';
  insert into public.bones (from_user, to_user, dog, companion)
  values (me, target.user_id, mine.dog_name, mine.companion);

  -- La conversation entre vous deux (une seule, quel que soit le nombre d'os).
  insert into public.conversations (user_a, user_b)
  values (least(me, target.user_id), greatest(me, target.user_id))
  on conflict (user_a, user_b) do nothing;
  select c.id into conv from public.conversations c
  where c.user_a = least(me, target.user_id) and c.user_b = greatest(me, target.user_id);

  if char_length(btrim(coalesce(p_note, ''))) > 0 then
    perform public._chat_post(conv, me, p_note);
  end if;
  return true;
end;
$$;

-- Mes conversations, les plus récentes d'abord. Celles que j'ai bloquées n'apparaissent plus.
create or replace function public.my_conversations()
returns table (conv_id uuid, other_name text, other_companion text, last_body text, last_at timestamptz,
               unread integer, unavailable boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id,
         coalesce(nullif(pr.first_name, ''), 'Un marcheur'),
         coalesce(pr.companion, 'Milo'),
         lm.body,
         coalesce(lm.sent_at, c.created_at),
         (select count(*)::integer from public.chat_messages m
           where m.conv_id = c.id and m.sender <> auth.uid() and m.id > coalesce(r.upto, 0)),
         exists (select 1 from public.chat_blocks b where b.blocker = o.other and b.blocked = auth.uid())
  from public.conversations c
  cross join lateral (select case when c.user_a = auth.uid() then c.user_b else c.user_a end as other) o
  left join public.profiles pr on pr.id = o.other
  left join public.chat_reads r on r.conv_id = c.id and r.user_id = auth.uid()
  left join lateral (select m.body, m.sent_at from public.chat_messages m where m.conv_id = c.id order by m.id desc limit 1) lm on true
  where auth.uid() in (c.user_a, c.user_b)
    and not exists (select 1 from public.chat_blocks b where b.blocker = auth.uid() and b.blocked = o.other)
  order by 5 desc
  limit 100;
$$;

-- Les 200 derniers messages d'une conversation, du plus ancien au plus récent. Les marque comme lus.
create or replace function public.conversation_messages(p_conv uuid)
returns table (m_id bigint, m_mine boolean, m_body text, m_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me  uuid := auth.uid();
  top bigint;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  if not exists (select 1 from public.conversations c where c.id = p_conv and me in (c.user_a, c.user_b)) then
    raise exception 'Chat: Cette conversation n’existe plus.';
  end if;
  select max(x.id) into top from public.chat_messages x where x.conv_id = p_conv;
  if top is not null then
    insert into public.chat_reads (conv_id, user_id, upto) values (p_conv, me, top)
    on conflict (conv_id, user_id) do update set upto = greatest(public.chat_reads.upto, excluded.upto);
  end if;
  return query
    select t.id, t.sender = me, t.body, t.sent_at
    from (select m.id, m.sender, m.body, m.sent_at from public.chat_messages m
          where m.conv_id = p_conv order by m.id desc limit 200) t
    order by t.id;
end;
$$;

create or replace function public.send_message(p_conv uuid, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Non connecté';
  end if;
  perform public._chat_post(p_conv, auth.uid(), p_body);
end;
$$;

-- Bloque l'autre personne : la conversation disparaît de ma liste, et plus rien ne passe dans les deux sens.
create or replace function public.block_conversation(p_conv uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me    uuid := auth.uid();
  conv  record;
  other uuid;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  select * into conv from public.conversations c where c.id = p_conv and me in (c.user_a, c.user_b);
  if not found then
    return;
  end if;
  other := case when conv.user_a = me then conv.user_b else conv.user_a end;
  insert into public.chat_blocks (blocker, blocked) values (me, other) on conflict do nothing;
end;
$$;

-- Signale l'autre personne (la conversation est conservée pour examen) et la bloque.
create or replace function public.report_conversation(p_conv uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me    uuid := auth.uid();
  conv  record;
  other uuid;
begin
  if me is null then
    raise exception 'Non connecté';
  end if;
  select * into conv from public.conversations c where c.id = p_conv and me in (c.user_a, c.user_b);
  if not found then
    return;
  end if;
  other := case when conv.user_a = me then conv.user_b else conv.user_a end;
  insert into public.chat_reports (reporter, conv_id, reported, reason)
  values (me, p_conv, other, left(coalesce(p_reason, ''), 200))
  on conflict do nothing;
  insert into public.chat_blocks (blocker, blocked) values (me, other) on conflict do nothing;
end;
$$;

revoke all on function public._chat_post(uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.send_bone(text, text) from public, anon;
revoke all on function public.my_conversations() from public, anon;
revoke all on function public.conversation_messages(uuid) from public, anon;
revoke all on function public.send_message(uuid, text) from public, anon;
revoke all on function public.block_conversation(uuid) from public, anon;
revoke all on function public.report_conversation(uuid, text) from public, anon;
grant execute on function public.send_bone(text, text) to authenticated;
grant execute on function public.my_conversations() to authenticated;
grant execute on function public.conversation_messages(uuid) to authenticated;
grant execute on function public.send_message(uuid, text) to authenticated;
grant execute on function public.block_conversation(uuid) to authenticated;
grant execute on function public.report_conversation(uuid, text) to authenticated;
