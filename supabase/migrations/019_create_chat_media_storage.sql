-- Photos, videos, documents and voice notes. Private: files open only through
-- short-lived signed links, and only for the two people in the conversation.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-media', 'chat-media', false, 26214400, array[
  'image/jpeg', 'image/png', 'image/webp',
  'video/mp4', 'video/webm', 'video/quicktime',
  'audio/mp4', 'audio/aac', 'audio/mpeg', 'audio/webm', 'audio/ogg', 'audio/wav',
  'application/pdf', 'text/plain', 'text/csv', 'application/zip',
  'application/msword', 'application/vnd.ms-excel', 'application/vnd.ms-powerpoint',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation'])
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Which kind of message a file may become. Null means none.
create function private.media_kind(mime text) returns text
language sql immutable set search_path = '' as $$
  select case
    when mime in ('image/jpeg', 'image/png', 'image/webp') then 'image'
    when mime in ('video/mp4', 'video/webm', 'video/quicktime') then 'video'
    when mime like 'audio/%' then 'audio'
    when mime like 'application/%' or mime in ('text/plain', 'text/csv') then 'document'
  end;
$$;

-- Files live at <conversation id>/<uploader id>/<message id>.<extension>.
create function private.can_upload_chat_media(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.[a-z0-9]{1,5}$'
    and split_part(path, '/', 2) = auth.uid()::text
    and exists (
      select 1 from public.conversations c
      where c.id::text = split_part(path, '/', 1)
        and auth.uid() in (c.user_one_id, c.user_two_id)
        and private.are_friends(c.user_one_id, c.user_two_id)
        and not private.is_blocked_between(c.user_one_id, c.user_two_id)
    );
$$;

-- A file opens while the caller can still see a message that uses it. The
-- uploader also sees a file that is not sent yet.
create function private.can_open_chat_media(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (
    exists (
      select 1
      from public.message_media d
      join public.messages m on m.id = d.message_id
      join public.conversation_members cm
        on cm.conversation_id = m.conversation_id and cm.user_id = auth.uid()
      where d.path = can_open_chat_media.path
        and m.deleted_for_everyone_at is null
        and m.seq > cm.cleared_seq
        and not exists (
          select 1 from public.message_deletions x
          where x.message_id = m.id and x.user_id = auth.uid()
        )
    )
    or (split_part(path, '/', 2) = auth.uid()::text
        and not exists (select 1 from public.message_media d
                        where d.path = can_open_chat_media.path))
  );
$$;

-- An upload that never became a message may be taken back by its owner.
create function private.can_discard_chat_media(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select split_part(path, '/', 2) = auth.uid()::text
    and not exists (select 1 from public.message_media d
                    where d.path = can_discard_chat_media.path);
$$;

revoke execute on function
  private.media_kind(text), private.can_upload_chat_media(text),
  private.can_open_chat_media(text), private.can_discard_chat_media(text)
from public, anon, authenticated;
grant execute on function
  private.can_upload_chat_media(text), private.can_open_chat_media(text),
  private.can_discard_chat_media(text)
to authenticated;

-- No update policy: a sent file can never be swapped for another one.
create policy "Members can upload chat media" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'chat-media' and private.can_upload_chat_media(name));
create policy "Members can open chat media" on storage.objects
  for select to authenticated
  using (bucket_id = 'chat-media' and private.can_open_chat_media(name));
create policy "Uploaders can discard unsent chat media" on storage.objects
  for delete to authenticated
  using (bucket_id = 'chat-media' and private.can_discard_chat_media(name));

-- For a server job with the service_role key: files that no visible message
-- uses. Delete them through the Storage API, never with SQL.
create function public.list_abandoned_chat_media(max_rows int default 500)
returns table (path text)
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
  where o.bucket_id = 'chat-media'
    and o.created_at < now() - interval '1 day'
    and not exists (select 1 from public.message_media d where d.path = o.name)
  order by o.created_at
  limit least(max_rows, 1000);
$$;
revoke execute on function public.list_abandoned_chat_media(int)
from public, anon, authenticated;
grant execute on function public.list_abandoned_chat_media(int) to service_role;
