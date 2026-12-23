-- Each person has one private channel, presence:<user id>. Only they can
-- announce themselves on it, and only people allowed to see their last seen can
-- listen. Turn off "Allow public access" in Realtime settings so that private
-- channels are the only kind.
grant usage on schema private to authenticated;
grant execute on function private.can_see_presence(uuid) to authenticated;

create function private.presence_topic_owner() returns uuid
language sql stable set search_path = '' as $$
  select case
    when realtime.topic() ~ '^presence:[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
    then substr(realtime.topic(), 10)::uuid
  end;
$$;
revoke execute on function private.presence_topic_owner() from public, anon;
grant execute on function private.presence_topic_owner() to authenticated;

create policy "Listen to visible presence" on realtime.messages
  for select to authenticated
  using (extension = 'presence'
         and private.can_see_presence((select private.presence_topic_owner())));

create policy "Announce own presence" on realtime.messages
  for insert to authenticated
  with check (extension = 'presence'
              and (select private.presence_topic_owner()) = (select auth.uid()));
