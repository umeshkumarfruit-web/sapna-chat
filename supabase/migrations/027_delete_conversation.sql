-- "Delete chat" clears a chat and takes it off the list, for one person only.
-- It returns with the next message, from either side.
alter table public.conversation_members
  -- Up to here the chat was deleted. Later messages list it again.
  add column deleted_seq bigint not null default 0;

-- As in 020, plus is_listed.
create or replace function private.conversation_json(chat public.conversations, me uuid)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', chat.id, 'peer_id', peer.user_id, 'version', chat.version,
    'updated_at', coalesce(chat.last_message_at, chat.created_at),
    'can_write', private.are_friends(me, peer.user_id)
                 and not private.is_blocked_between(me, peer.user_id),
    'is_muted', mine.is_muted, 'is_archived', mine.is_archived,
    'is_pinned', mine.is_pinned, 'is_listed', chat.last_message_seq > mine.deleted_seq,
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

create function public.delete_conversation(conversation uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  -- Locked: a message that arrives now comes either before or after.
  chat public.conversations := private.open_membership(conversation, true);
begin
  perform public.clear_conversation(chat.id);
  update public.conversation_members cm
  set deleted_seq = chat.last_message_seq, is_pinned = false, is_archived = false
  where cm.conversation_id = chat.id and cm.user_id = auth.uid();
end;
$$;
revoke execute on function public.delete_conversation(uuid) from public, anon;
grant execute on function public.delete_conversation(uuid) to authenticated;

-- Tells the other devices of this person.
create trigger conversation_members_deleted_notify
  after update on public.conversation_members
  for each row when (new.deleted_seq <> old.deleted_seq)
  execute function private.notify_own_inbox();
