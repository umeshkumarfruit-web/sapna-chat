-- Reading and writing messages. Every function takes the caller from the session
-- and gives the same answer for a conversation that is missing and one that
-- belongs to other people.

-- Locks the conversation, so changes get their numbers one after the other.
create function private.open_membership(p_conversation uuid, p_lock boolean)
returns public.conversations
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  chat public.conversations;
begin
  if p_lock then
    select c.* into chat from public.conversations c
    where c.id = p_conversation and me in (c.user_one_id, c.user_two_id) for update;
  else
    select c.* into chat from public.conversations c
    where c.id = p_conversation and me in (c.user_one_id, c.user_two_id);
  end if;
  if not found then
    raise exception using errcode = 'P0001', message = 'conversation_unavailable';
  end if;
  return chat;
end;
$$;

-- Only friends without a block can write. The pair lock makes a block or an
-- unfriend that happens at the same moment come either before or after.
create function private.open_for_writing(p_conversation uuid)
returns public.conversations
language plpgsql security definer set search_path = '' as $$
declare
  chat public.conversations := private.open_membership(p_conversation, false);
begin
  perform private.lock_pair(chat.user_one_id, chat.user_two_id);
  if not private.are_friends(chat.user_one_id, chat.user_two_id)
     or private.is_blocked_between(chat.user_one_id, chat.user_two_id) then
    raise exception using errcode = 'P0001', message = 'messaging_unavailable';
  end if;
  return private.open_membership(p_conversation, true);
end;
$$;

create function private.next_version(p_conversation uuid) returns bigint
language sql volatile security definer set search_path = '' as $$
  update public.conversations set version = version + 1, updated_at = now()
  where id = p_conversation returning version;
$$;

-- A message the caller can see, or an error.
create function private.visible_message(p_message uuid) returns public.messages
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_message public.messages;
begin
  select m.* into found_message
  from public.messages m
  join public.conversation_members cm
    on cm.conversation_id = m.conversation_id and cm.user_id = me
  where m.id = p_message and m.seq > cm.cleared_seq
    and not exists (select 1 from public.message_deletions x
                    where x.message_id = m.id and x.user_id = me
                      and x.deletion_type = 'for_me');
  if not found then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  return found_message;
end;
$$;

-- What the app receives for one message. A deleted message carries nothing but
-- its place. A reply shows its original only if the caller can still see it.
create function private.message_json(m public.messages, me uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'id', m.id, 'conversation_id', m.conversation_id, 'sender_id', m.sender_id,
    'type', m.message_type, 'seq', m.seq, 'version', m.version,
    'created_at', m.created_at, 'edited_at', m.edited_at,
    'deleted', case when m.deleted_for_everyone_at is not null then true end
  )) || case when m.deleted_for_everyone_at is not null then '{}'::jsonb else
    jsonb_strip_nulls(jsonb_build_object(
      'content', m.content,
      'forwarded', case when m.is_forwarded then true end,
      'media', (select to_jsonb(d) - 'message_id' from public.message_media d
                where d.message_id = m.id),
      'reactions', (select jsonb_agg(jsonb_build_object(
                      'user_id', r.user_id, 'emoji', r.emoji) order by r.created_at)
                    from public.message_reactions r where r.message_id = m.id),
      'reply', (
        select case
          when o.deleted_for_everyone_at is not null or o.seq <= cm.cleared_seq
            or exists (select 1 from public.message_deletions x
                       where x.message_id = o.id and x.user_id = me)
          then jsonb_build_object('id', o.id, 'unavailable', true)
          else jsonb_strip_nulls(jsonb_build_object(
            'id', o.id, 'sender_id', o.sender_id, 'type', o.message_type,
            'content', left(o.content, 200),
            'file_name', (select d.file_name from public.message_media d
                          where d.message_id = o.id))) end
        from public.messages o
        join public.conversation_members cm
          on cm.conversation_id = o.conversation_id and cm.user_id = me
        where o.id = m.reply_to_message_id)
    )) end;
$$;

-- Reading ----------------------------------------------------------------------
create function private.conversation_json(chat public.conversations, me uuid)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', chat.id, 'peer_id', peer.user_id, 'version', chat.version,
    'updated_at', coalesce(chat.last_message_at, chat.created_at),
    'can_write', private.are_friends(me, peer.user_id)
                 and not private.is_blocked_between(me, peer.user_id),
    'is_muted', mine.is_muted, 'is_archived', mine.is_archived,
    'is_pinned', mine.is_pinned,
    'last_read_seq', mine.last_read_seq, 'cleared_seq', mine.cleared_seq,
    'peer_delivered_seq', peer.last_delivered_seq,
    -- Hiding your own receipts also hides those of others.
    'peer_read_seq', case when my_settings.read_receipts_enabled
                          then peer.shared_read_seq else 0 end,
    'unread', (select count(*) from (
        select 1 from public.messages m
        where m.conversation_id = chat.id and m.sender_id <> me
          and m.seq > greatest(mine.last_read_seq, mine.cleared_seq)
          and m.deleted_for_everyone_at is null
          and not exists (select 1 from public.message_deletions x
                          where x.message_id = m.id and x.user_id = me)
        limit 100) unread_messages),
    -- Someone who blocked the caller becomes nameless, as everywhere else.
    'peer', (select to_jsonb(p) from public.get_public_profiles(array[peer.user_id]) p),
    'peer_can_see_presence', private.can_see_presence(peer.user_id),
    'last_message', (
        select private.message_json(m, me) from public.messages m
        where m.conversation_id = chat.id and m.seq > mine.cleared_seq
          and not exists (select 1 from public.message_deletions x
                          where x.message_id = m.id and x.user_id = me
                            and x.deletion_type = 'for_me')
        order by m.seq desc limit 1)
  )
  from public.conversation_members mine
  join public.conversation_members peer
    on peer.conversation_id = mine.conversation_id and peer.user_id <> me
  join public.user_settings my_settings on my_settings.user_id = me
  where mine.conversation_id = chat.id and mine.user_id = me;
$$;

-- Returns the conversation with a friend, and creates it the first time. An
-- existing one also opens after an unfriend or a block, but only for reading.
create function public.open_conversation(target uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  chat public.conversations;
begin
  if target is null or target = me then
    raise exception using errcode = 'P0001', message = 'user_unavailable';
  end if;
  perform private.lock_pair(me, target);
  select c.* into chat from public.conversations c
  where c.user_one_id = least(me, target) and c.user_two_id = greatest(me, target);
  if not found then
    if not private.are_friends(me, target) or private.is_blocked_between(me, target) then
      raise exception using errcode = 'P0001', message = 'messaging_unavailable';
    end if;
    insert into public.conversations (user_one_id, user_two_id)
    values (least(me, target), greatest(me, target)) returning * into chat;
    insert into public.conversation_members (conversation_id, user_id)
    values (chat.id, me), (chat.id, target);
  end if;
  return private.conversation_json(chat, me);
end;
$$;

create function public.get_conversation(conversation uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select private.conversation_json(c, auth.uid()) from public.conversations c
  where c.id = conversation and auth.uid() in (c.user_one_id, c.user_two_id);
$$;

-- Chats without any message stay out of the list until someone writes.
create function public.get_conversations() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(private.conversation_json(c, auth.uid())
                            order by c.last_message_at desc), '[]'::jsonb)
  from (
    select c.* from public.conversations c
    join public.conversation_members m
      on m.conversation_id = c.id and m.user_id = auth.uid()
    where c.last_message_seq > 0
    order by c.last_message_at desc limit 500
  ) c;
$$;

-- One page, newest first. before_seq continues with older messages.
create function public.get_messages(
  conversation uuid, before_seq bigint default null, page_size int default 40
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  size int := least(greatest(coalesce(page_size, 40), 1), 200);
begin
  if not exists (select 1 from public.conversation_members cm
                 where cm.conversation_id = conversation and cm.user_id = me) then
    raise exception using errcode = 'P0001', message = 'conversation_unavailable';
  end if;
  return coalesce((
    select jsonb_agg(private.message_json(page, me) order by page.seq desc)
    from (
      select m.* from public.messages m
      join public.conversation_members cm
        on cm.conversation_id = m.conversation_id and cm.user_id = me
      where m.conversation_id = conversation and m.seq > cm.cleared_seq
        and (before_seq is null or m.seq < before_seq)
        and not exists (select 1 from public.message_deletions x
                        where x.message_id = m.id and x.user_id = me
                          and x.deletion_type = 'for_me')
      order by m.seq desc limit size
    ) page
  ), '[]'::jsonb);
end;
$$;

-- What changed since a version the app already has, oldest change first. Ask
-- again with the last version while the answer is full.
create function public.get_message_changes(
  conversation uuid, since_version bigint, page_size int default 200
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  if not exists (select 1 from public.conversation_members cm
                 where cm.conversation_id = conversation and cm.user_id = me) then
    raise exception using errcode = 'P0001', message = 'conversation_unavailable';
  end if;
  return coalesce((
    select jsonb_agg(private.message_json(page, me) order by page.version)
    from (
      select m.* from public.messages m
      join public.conversation_members cm
        on cm.conversation_id = m.conversation_id and cm.user_id = me
      where m.conversation_id = conversation and m.version > since_version
        and m.seq > cm.cleared_seq
        and not exists (select 1 from public.message_deletions x
                        where x.message_id = m.id and x.user_id = me
                          and x.deletion_type = 'for_me')
      order by m.version limit least(greatest(coalesce(page_size, 200), 1), 200)
    ) page
  ), '[]'::jsonb);
end;
$$;

-- Searches one conversation, or all of the caller's when it is null.
create function public.search_messages(
  query text, conversation uuid default null, before_time timestamptz default null,
  page_size int default 30
) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  term text := lower(btrim(coalesce(query, '')));
begin
  if char_length(term) < 2 then return '[]'::jsonb; end if;
  term := '%' || replace(replace(replace(left(term, 100), '\', '\\'), '%', '\%'), '_', '\_') || '%';
  return coalesce((
    select jsonb_agg(private.message_json(hit, me) order by hit.created_at desc)
    from (
      select m.* from public.messages m
      join public.conversation_members cm
        on cm.conversation_id = m.conversation_id and cm.user_id = me
      where (conversation is null or m.conversation_id = conversation)
        and lower(m.content) like term
        and m.seq > cm.cleared_seq
        and (before_time is null or m.created_at < before_time)
        and not exists (select 1 from public.message_deletions x
                        where x.message_id = m.id and x.user_id = me)
      order by m.created_at desc
      limit least(greatest(coalesce(page_size, 30), 1), 50)
    ) hit
  ), '[]'::jsonb);
end;
$$;

-- Writing ----------------------------------------------------------------------
-- Slows down floods. Far above what a person can type.
create function private.require_pace(me uuid) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if (select count(*) from public.messages m
      where m.sender_id = me and m.created_at > now() - interval '1 minute') >= 120 then
    raise exception using errcode = 'P0001', message = 'message_limit';
  end if;
end;
$$;

create function private.add_message(
  chat public.conversations, p_id uuid, p_sender uuid, p_type text, p_content text,
  p_reply uuid, p_source uuid, p_forwarded boolean
) returns public.messages
language plpgsql security definer set search_path = '' as $$
declare
  added public.messages;
  number bigint;
  change bigint;
begin
  update public.conversations c
  set version = c.version + 1, last_message_seq = c.last_message_seq + 1,
      last_message_at = now(), updated_at = now()
  where c.id = chat.id returning c.last_message_seq, c.version into number, change;
  insert into public.messages (id, conversation_id, sender_id, message_type, content,
    reply_to_message_id, forwarded_from_message_id, is_forwarded, seq, version)
  values (p_id, chat.id, p_sender, p_type, p_content, p_reply, p_source,
    p_forwarded, number, change)
  returning * into added;
  update public.conversations set last_message_id = p_id where id = chat.id;
  -- A new message brings an archived chat back for people who want that.
  update public.conversation_members cm set is_archived = false
  from public.user_settings s
  where cm.conversation_id = chat.id and cm.is_archived
    and s.user_id = cm.user_id and not s.keep_archived;
  return added;
end;
$$;

-- For files, media holds only what the server cannot know: extension, name,
-- size in pixels, length and waveform. Path, type and size come from storage.
create function public.send_message(
  message_id uuid, conversation uuid, message_type text default 'text',
  content text default null, reply_to uuid default null, media jsonb default null
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  chat public.conversations := private.open_for_writing(conversation);
  sent public.messages;
  body text := nullif(btrim(content), '');
  file_path text;
  file_info jsonb;
begin
  select m.* into sent from public.messages m where m.id = send_message.message_id;
  if found then
    if sent.sender_id = me and sent.conversation_id = chat.id then
      return private.message_json(sent, me);
    end if;
    raise exception using errcode = 'P0001', message = 'message_invalid';
  end if;
  if message_id is null
     or message_type not in ('text', 'image', 'video', 'document', 'audio')
     or (message_type = 'text' and (body is null or media is not null))
     or (message_type <> 'text' and media is null)
     or char_length(body) > 4000 then
    raise exception using errcode = 'P0001', message = 'message_invalid';
  end if;
  perform private.require_pace(me);
  if reply_to is not null
     and (private.visible_message(reply_to)).conversation_id <> chat.id then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;

  if media is not null then
    file_path := chat.id || '/' || me || '/' || message_id || '.'
                 || coalesce(media ->> 'extension', '');
    select o.metadata into file_info from storage.objects o
    where o.bucket_id = 'chat-media' and o.name = file_path;
    if file_info is null
       or private.media_kind(file_info ->> 'mimetype') is distinct from message_type then
      raise exception using errcode = 'P0001', message = 'media_invalid';
    end if;
  end if;

  sent := private.add_message(chat, message_id, me, message_type, body, reply_to, null, false);
  if media is not null then
    insert into public.message_media (message_id, path, mime_type, size_bytes,
      file_name, width, height, duration_ms, waveform)
    values (sent.id, file_path, file_info ->> 'mimetype', (file_info ->> 'size')::bigint,
      coalesce(nullif(left(regexp_replace(media ->> 'file_name', '[[:cntrl:]/\\]', '', 'g'), 200), ''), 'File'),
      (media ->> 'width')::int, (media ->> 'height')::int, (media ->> 'duration_ms')::int,
      case when jsonb_typeof(media -> 'waveform') = 'array' then
        array(select value::smallint from jsonb_array_elements_text(media -> 'waveform')) end);
  end if;
  return private.message_json(sent, me);
exception
  when check_violation or invalid_text_representation or numeric_value_out_of_range then
    raise exception using errcode = 'P0001', message = 'message_invalid';
end;
$$;

-- Own text and captions, for 15 minutes.
create function public.edit_message(message_id uuid, content text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  target public.messages := private.visible_message(message_id);
  body text := nullif(btrim(content), '');
begin
  perform private.open_for_writing(target.conversation_id);
  select m.* into target from public.messages m where m.id = target.id;
  if target.sender_id <> me or target.deleted_for_everyone_at is not null
     or target.is_forwarded or target.message_type in ('audio', 'system') then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  if target.created_at < now() - interval '15 minutes' then
    raise exception using errcode = 'P0001', message = 'edit_expired';
  end if;
  if (target.message_type = 'text' and body is null) or char_length(body) > 4000 then
    raise exception using errcode = 'P0001', message = 'message_invalid';
  end if;
  if body is distinct from target.content then
    update public.messages m
    set content = body, edited_at = now(), updated_at = now(),
        version = private.next_version(target.conversation_id)
    where m.id = target.id returning m.* into target;
  end if;
  return private.message_json(target, me);
end;
$$;

-- Own messages, for 24 hours. Works after a block too. The words, the file entry
-- and the reactions are really removed, not just hidden.
create function public.delete_message_for_everyone(message_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  target public.messages := private.visible_message(message_id);
begin
  perform private.open_membership(target.conversation_id, true);
  select m.* into target from public.messages m where m.id = target.id;
  if target.sender_id <> me then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  if target.deleted_for_everyone_at is null then
    if target.created_at < now() - interval '24 hours' then
      raise exception using errcode = 'P0001', message = 'delete_expired';
    end if;
    delete from public.message_media d where d.message_id = target.id;
    delete from public.message_reactions r where r.message_id = target.id;
    insert into public.message_deletions (message_id, user_id, deletion_type)
    values (target.id, me, 'for_everyone') on conflict do nothing;
    update public.messages m
    set content = null, deleted_for_everyone_at = now(), updated_at = now(),
        edited_at = null, version = private.next_version(target.conversation_id)
    where m.id = target.id returning m.* into target;
  end if;
  return private.message_json(target, me);
end;
$$;

create function public.delete_messages_for_me(message_ids uuid[]) returns void
language sql volatile security definer set search_path = '' as $$
  insert into public.message_deletions (message_id, user_id, deletion_type)
  select m.id, auth.uid(), 'for_me'
  from public.messages m
  join public.conversation_members cm
    on cm.conversation_id = m.conversation_id and cm.user_id = auth.uid()
  where m.id = any (message_ids[1:200])
  on conflict do nothing;
$$;

-- Null removes the reaction.
create function public.set_reaction(message_id uuid, emoji text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  target public.messages := private.visible_message(message_id);
begin
  perform private.open_for_writing(target.conversation_id);
  select m.* into target from public.messages m where m.id = target.id;
  if target.deleted_for_everyone_at is not null or target.message_type = 'system' then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  if set_reaction.emoji is null then
    delete from public.message_reactions r where r.message_id = target.id and r.user_id = me;
  else
    insert into public.message_reactions as r (message_id, user_id, emoji)
    values (target.id, me, set_reaction.emoji)
    on conflict on constraint message_reactions_once
    do update set emoji = excluded.emoji, created_at = now()
    where r.emoji <> excluded.emoji;
  end if;
  if found then
    update public.messages m set version = private.next_version(target.conversation_id)
    where m.id = target.id returning m.* into target;
  end if;
  return private.message_json(target, me);
exception when check_violation then
  raise exception using errcode = 'P0001', message = 'message_invalid';
end;
$$;

-- Copies a message into another conversation. The receiver learns that it was
-- forwarded, not from whom.
create function public.forward_message(
  message_id uuid, new_message_id uuid, conversation uuid
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  source public.messages := private.visible_message(message_id);
  chat public.conversations := private.open_for_writing(conversation);
  sent public.messages;
begin
  select m.* into sent from public.messages m where m.id = new_message_id;
  if found then
    if sent.sender_id = me and sent.conversation_id = chat.id then
      return private.message_json(sent, me);
    end if;
    raise exception using errcode = 'P0001', message = 'message_invalid';
  end if;
  -- Holds a delete for everyone back until the copy is complete.
  select m.* into source from public.messages m where m.id = source.id for share;
  if new_message_id is null or source.deleted_for_everyone_at is not null
     or source.message_type = 'system' then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  perform private.require_pace(me);
  sent := private.add_message(chat, new_message_id, me, source.message_type,
                              source.content, null, source.id, true);
  insert into public.message_media
  select sent.id, d.path, d.mime_type, d.size_bytes, d.file_name, d.width, d.height,
         d.duration_ms, d.waveform
  from public.message_media d where d.message_id = source.id;
  return private.message_json(sent, me);
end;
$$;

-- Receipts ---------------------------------------------------------------------
-- One call covers everything up to a message, however many there are.
create function private.mark_seen(p_conversation uuid, p_seq bigint, p_read boolean)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  chat public.conversations := private.open_membership(p_conversation, true);
  me uuid := auth.uid();
  mine public.conversation_members;
  upto bigint := least(p_seq, chat.last_message_seq);
  shares boolean;
begin
  select cm.* into mine from public.conversation_members cm
  where cm.conversation_id = chat.id and cm.user_id = me;
  if upto is null or upto <= (case when p_read then mine.last_read_seq
                              else mine.last_delivered_seq end) then
    return;
  end if;
  shares := p_read and (select s.read_receipts_enabled from public.user_settings s
                        where s.user_id = me)
            and not private.is_blocked_between(chat.user_one_id, chat.user_two_id);

  insert into public.message_receipts as r (message_id, user_id, read_at)
  select m.id, me, case when shares then now() end
  from public.messages m
  where m.conversation_id = chat.id and m.sender_id <> me and m.seq <= upto
    and m.seq > (case when p_read then mine.last_read_seq else mine.last_delivered_seq end)
  on conflict on constraint message_receipts_once
  do update set read_at = coalesce(r.read_at, excluded.read_at);

  update public.conversation_members cm
  set last_delivered_seq = greatest(cm.last_delivered_seq, upto),
      last_read_seq = case when p_read then upto else cm.last_read_seq end,
      last_read_at = case when p_read then now() else cm.last_read_at end,
      shared_read_seq = case when shares then upto else cm.shared_read_seq end
  where cm.id = mine.id;
end;
$$;

create function public.mark_read(conversation uuid, up_to_seq bigint) returns void
language sql volatile security definer set search_path = '' as $$
  select private.mark_seen(conversation, up_to_seq, true);
$$;

-- Called when the app has received the chat list, for all chats at once.
create function public.mark_delivered() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  chat record;
begin
  for chat in
    select c.id, c.last_message_seq
    from public.conversations c
    join public.conversation_members cm on cm.conversation_id = c.id and cm.user_id = me
    where cm.last_delivered_seq < c.last_message_seq
      and not private.is_blocked_between(c.user_one_id, c.user_two_id)
    order by c.id limit 500
  loop
    perform private.mark_seen(chat.id, chat.last_message_seq, false);
  end loop;
end;
$$;

-- Chat list ---------------------------------------------------------------------
-- Null leaves a flag as it is.
create function public.set_conversation_flags(
  conversation uuid, pinned boolean default null, archived boolean default null,
  muted boolean default null
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.open_membership(conversation, false);
  update public.conversation_members cm
  set is_pinned = coalesce(pinned, cm.is_pinned),
      is_archived = coalesce(archived, cm.is_archived),
      is_muted = coalesce(muted, cm.is_muted)
  where cm.conversation_id = conversation and cm.user_id = auth.uid();
end;
$$;

create function public.archive_all_conversations(archived boolean) returns void
language sql volatile security definer set search_path = '' as $$
  update public.conversation_members cm set is_archived = archived
  where cm.user_id = auth.uid() and archived is not null;
$$;

-- Hides the messages so far for the caller. Without a conversation, in all.
create function public.clear_conversation(conversation uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  if conversation is not null then
    perform private.open_membership(conversation, false);
  end if;
  update public.conversation_members cm
  set cleared_seq = c.last_message_seq,
      last_read_seq = greatest(cm.last_read_seq, c.last_message_seq)
  from public.conversations c
  where c.id = cm.conversation_id and cm.user_id = me
    and (conversation is null or c.id = conversation);
end;
$$;

revoke execute on all functions in schema private from public, anon;
revoke execute on function
  private.open_membership(uuid, boolean), private.open_for_writing(uuid),
  private.next_version(uuid), private.visible_message(uuid),
  private.message_json(public.messages, uuid),
  private.conversation_json(public.conversations, uuid),
  private.require_pace(uuid),
  private.add_message(public.conversations, uuid, uuid, text, text, uuid, uuid, boolean),
  private.mark_seen(uuid, bigint, boolean)
from authenticated;

do $$
declare
  signature text;
begin
  foreach signature in array array[
    'open_conversation(uuid)', 'get_conversation(uuid)', 'get_conversations()',
    'get_messages(uuid, bigint, int)', 'get_message_changes(uuid, bigint, int)',
    'search_messages(text, uuid, timestamptz, int)',
    'send_message(uuid, uuid, text, text, uuid, jsonb)', 'edit_message(uuid, text)',
    'delete_message_for_everyone(uuid)', 'delete_messages_for_me(uuid[])',
    'set_reaction(uuid, text)', 'forward_message(uuid, uuid, uuid)',
    'mark_read(uuid, bigint)', 'mark_delivered()',
    'set_conversation_flags(uuid, boolean, boolean, boolean)',
    'archive_all_conversations(boolean)', 'clear_conversation(uuid)'
  ] loop
    execute format('revoke execute on function public.%s from public, anon', signature);
    execute format('grant execute on function public.%s to authenticated', signature);
  end loop;
end;
$$;
