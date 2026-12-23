-- Tells people that their connections changed, on one private Realtime channel
-- each: connections:<user id>. The message is empty. The app then reads the
-- new state through get_connections, so a channel can never leak a row.
create function private.notify_connections() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  changed jsonb;
  column_name text;
begin
  if tg_op = 'DELETE' then
    changed := to_jsonb(old);
  else
    changed := to_jsonb(new);
  end if;
  -- The trigger lists the columns that hold the people to tell.
  foreach column_name in array tg_argv loop
    perform realtime.send(
      '{}'::jsonb, 'changed', 'connections:' || (changed ->> column_name), true
    );
  end loop;
  return null;
end;
$$;
revoke execute on function private.notify_connections() from public, anon, authenticated;

create trigger friend_requests_notify
  after insert or update or delete on public.friend_requests
  for each row execute function private.notify_connections('sender_id', 'receiver_id');
create trigger friendships_notify
  after insert or delete on public.friendships
  for each row execute function private.notify_connections('user_one_id', 'user_two_id');
-- Only the blocker's own devices. The blocked person is not told.
create trigger blocked_users_notify
  after insert or delete on public.blocked_users
  for each row execute function private.notify_connections('blocker_id');

-- Listening only, and only to your own channel. There is no insert policy, so
-- the app cannot send on it.
create policy "Listen to own connections" on realtime.messages
  for select to authenticated
  using (extension = 'broadcast'
         and (select realtime.topic()) = 'connections:' || (select auth.uid())::text);
