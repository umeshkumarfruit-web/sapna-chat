-- inbox:<user id> tells a person's devices that a conversation changed. It names
-- the conversation and nothing else: the app then asks for the changes, so no
-- message ever travels on a channel.
create function private.notify_inbox() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  chat uuid;
  member uuid;
begin
  if tg_table_name = 'conversations' then chat := new.id; else chat := new.conversation_id; end if;
  for member in select cm.user_id from public.conversation_members cm
                where cm.conversation_id = chat
  loop
    perform realtime.send(jsonb_build_object('conversation_id', chat),
                          'changed', 'inbox:' || member, true);
  end loop;
  return null;
end;
$$;

-- Private changes: only the person's own devices.
create function private.notify_own_inbox() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform realtime.send(jsonb_build_object('conversation_id', new.conversation_id),
                        'changed', 'inbox:' || new.user_id, true);
  return null;
end;
$$;

create trigger conversations_notify
  after update of version on public.conversations
  for each row when (new.version <> old.version)
  execute function private.notify_inbox();
-- Receipts the other person may see. Reads without receipts stay private.
create trigger conversation_members_receipts_notify
  after update on public.conversation_members
  for each row when (new.last_delivered_seq <> old.last_delivered_seq
                     or new.shared_read_seq <> old.shared_read_seq)
  execute function private.notify_inbox();
create trigger conversation_members_own_notify
  after update on public.conversation_members
  for each row when (new.last_read_seq <> old.last_read_seq
                     or new.cleared_seq <> old.cleared_seq
                     or new.is_pinned <> old.is_pinned
                     or new.is_archived <> old.is_archived
                     or new.is_muted <> old.is_muted)
  execute function private.notify_own_inbox();

-- typing:<conversation id> carries typing signals between the two people. They
-- are never stored. It closes with an unfriend or a block.
create function private.can_type_here() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.conversations c
    where 'typing:' || c.id = realtime.topic()
      and auth.uid() in (c.user_one_id, c.user_two_id)
      and private.are_friends(c.user_one_id, c.user_two_id)
      and not private.is_blocked_between(c.user_one_id, c.user_two_id)
  );
$$;
revoke execute on function
  private.notify_inbox(), private.notify_own_inbox(), private.can_type_here()
from public, anon, authenticated;
grant execute on function private.can_type_here() to authenticated;

create policy "Listen to own inbox" on realtime.messages
  for select to authenticated
  using (extension = 'broadcast'
         and (select realtime.topic()) = 'inbox:' || (select auth.uid())::text);
create policy "Hear typing" on realtime.messages
  for select to authenticated
  using (extension = 'broadcast' and (select private.can_type_here()));
create policy "Send typing" on realtime.messages
  for insert to authenticated
  with check (extension = 'broadcast' and (select private.can_type_here()));
