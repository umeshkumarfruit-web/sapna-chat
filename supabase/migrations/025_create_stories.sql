-- Stories: a photo or a few words, for friends, for 24 hours. Like messages,
-- the tables have no grants and no policies. The app uses the functions only.
create table public.stories (
  -- Made by the app, so sharing again after a lost answer changes nothing.
  id          uuid primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  -- The caption of a photo, or the whole story.
  content     text not null default '' check (char_length(content) <= 700),
  gradient    smallint not null default 0 check (gradient between 0 and 31),
  path        text,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null default now() + interval '24 hours',
  constraint stories_not_empty check (path is not null or btrim(content) <> '')
);
create index stories_user_idx on public.stories (user_id, expires_at);
create index stories_path_idx on public.stories (path) where path is not null;

create table public.story_views (
  story_id  uuid not null references public.stories (id) on delete cascade,
  viewer_id uuid not null references public.profiles (id) on delete cascade,
  viewed_at timestamptz not null default now(),
  liked_at  timestamptz,
  primary key (story_id, viewer_id)
);
create index story_views_viewer_idx on public.story_views (viewer_id);

alter table public.messages
  -- Stays true when the story is gone, so the chat can say so.
  add column is_story_reply boolean not null default false,
  add column story_id uuid references public.stories (id) on delete set null;
create index messages_story_idx on public.messages (story_id) where story_id is not null;

alter table public.stories enable row level security;
alter table public.story_views enable row level security;
revoke all on public.stories, public.story_views from public, anon, authenticated;
grant select, insert, update, delete on public.stories, public.story_views to service_role;

-- Friends see a story for 24 hours. Its owner can always look at it again, to
-- know what an answer was about.
create function private.can_see_story(s public.stories, me uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select me is not null and (s.user_id = me or (
    s.expires_at > now() and private.are_friends(s.user_id, me)
    and not private.is_blocked_between(s.user_id, me)));
$$;

create function private.visible_story(p_story uuid) returns public.stories
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  s public.stories;
begin
  select x.* into s from public.stories x where x.id = p_story;
  if not found or not private.can_see_story(s, me) then
    raise exception using errcode = 'P0001', message = 'story_unavailable';
  end if;
  return s;
end;
$$;

-- What the app receives for one story. Only its owner learns who watched.
create function private.story_json(s public.stories, me uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'id', s.id, 'user_id', s.user_id, 'content', s.content,
    'gradient', s.gradient, 'path', s.path, 'created_at', s.created_at,
    'seen', s.user_id = me or v.viewer_id is not null,
    'liked', v.liked_at is not null))
  from (select 1) one
  left join public.story_views v on v.story_id = s.id and v.viewer_id = me;
$$;

create function private.story_viewers(p_story uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'user', to_jsonb(p), 'viewed_at', v.viewed_at, 'liked', v.liked_at is not null)
    order by v.liked_at is null, v.viewed_at desc), '[]'::jsonb)
  from public.story_views v
  cross join lateral public.get_public_profiles(array[v.viewer_id]) p
  where v.story_id = p_story;
$$;

-- Reading ----------------------------------------------------------------------
-- Everyone's current stories, one entry per person, each oldest first.
create function public.get_stories() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'user', (select to_jsonb(p) from public.get_public_profiles(array[g.user_id]) p),
      'stories', g.stories) order by g.latest desc), '[]'::jsonb)
    from (
      select s.user_id, max(s.created_at) as latest,
        jsonb_agg(private.story_json(s, me)
          || case when s.user_id = me
             then jsonb_build_object('viewers', private.story_viewers(s.id))
             else '{}'::jsonb end
          order by s.created_at, s.id) as stories
      from public.stories s
      where s.expires_at > now()
        and (s.user_id = me or s.user_id in (
          select case when f.user_one_id = me then f.user_two_id else f.user_one_id end
          from public.friendships f where me in (f.user_one_id, f.user_two_id)))
        and private.can_see_story(s, me)
      group by s.user_id
    ) g
  );
end;
$$;

-- One story, opened from an answer in a chat. Null when it is gone.
create function public.get_story(story_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  return (
    select jsonb_build_object(
      'user', (select to_jsonb(p) from public.get_public_profiles(array[s.user_id]) p),
      'stories', jsonb_build_array(private.story_json(s, me)
        || case when s.user_id = me
           then jsonb_build_object('viewers', private.story_viewers(s.id))
           else '{}'::jsonb end))
    from public.stories s
    where s.id = get_story.story_id and private.can_see_story(s, me)
  );
end;
$$;

-- Writing ----------------------------------------------------------------------
-- For a photo, the file must be uploaded first. extension is null for words.
create function public.post_story(
  story_id uuid, content text default '', gradient int default 0,
  extension text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  owner uuid;
  file_path text;
begin
  select s.user_id into owner from public.stories s where s.id = post_story.story_id;
  if owner = me then return; end if;
  if owner is not null then
    raise exception using errcode = 'P0001', message = 'story_invalid';
  end if;
  if (select count(*) from public.stories s
      where s.user_id = me and s.created_at > now() - interval '24 hours') >= 50 then
    raise exception using errcode = 'P0001', message = 'story_limit';
  end if;
  if extension is not null then
    file_path := me || '/' || post_story.story_id || '.' || extension;
    if not exists (select 1 from storage.objects o
                   where o.bucket_id = 'stories' and o.name = file_path) then
      raise exception using errcode = 'P0001', message = 'media_invalid';
    end if;
  end if;
  insert into public.stories (id, user_id, content, gradient, path)
  values (post_story.story_id, me, btrim(coalesce(post_story.content, '')),
    post_story.gradient, file_path);
exception
  when check_violation or not_null_violation or numeric_value_out_of_range then
    raise exception using errcode = 'P0001', message = 'story_invalid';
end;
$$;

create function public.delete_story(story_id uuid) returns void
language sql volatile security definer set search_path = '' as $$
  delete from public.stories s
  where s.id = delete_story.story_id and s.user_id = private.require_user();
$$;

-- Watching, and liking. A like also counts as watching.
create function public.view_story(story_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  s public.stories := private.visible_story(story_id);
begin
  if s.user_id = auth.uid() then return; end if;
  insert into public.story_views (story_id, viewer_id) values (s.id, auth.uid())
  on conflict do nothing;
end;
$$;

create function public.like_story(story_id uuid, liked boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  s public.stories := private.visible_story(story_id);
begin
  if s.user_id = auth.uid() then
    raise exception using errcode = 'P0001', message = 'story_invalid';
  end if;
  insert into public.story_views as v (story_id, viewer_id, liked_at)
  values (s.id, auth.uid(), case when liked then now() end)
  on conflict on constraint story_views_pkey do update
  set liked_at = case when like_story.liked then coalesce(v.liked_at, now()) end;
end;
$$;

-- An answer to a story is a message in the conversation with its owner. Safe to
-- repeat, like send_message, also when the story ended in between.
create function public.reply_to_story(
  message_id uuid, conversation uuid, story_id uuid, content text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  s public.stories;
  sent public.messages;
begin
  perform public.send_message(message_id, conversation, 'text', content);
  select m.* into sent from public.messages m where m.id = reply_to_story.message_id;
  if not sent.is_story_reply then
    s := private.visible_story(story_id);
    if s.user_id = me or not exists (
      select 1 from public.conversations c
      where c.id = sent.conversation_id and s.user_id in (c.user_one_id, c.user_two_id)
    ) then
      raise exception using errcode = 'P0001', message = 'story_unavailable';
    end if;
    update public.messages m set is_story_reply = true, story_id = s.id
    where m.id = sent.id returning m.* into sent;
  end if;
  return private.message_json(sent, me);
end;
$$;

-- As in 020, plus the story that a message answers: empty when it ended.
create or replace function private.message_json(m public.messages, me uuid) returns jsonb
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
        where o.id = m.reply_to_message_id),
      'story', case when m.is_story_reply then coalesce(
        (select private.story_json(s, me) from public.stories s
         where s.id = m.story_id and private.can_see_story(s, me)), '{}'::jsonb) end
    )) end;
$$;

create or replace function private.push_words(m public.messages) returns text
language sql stable set search_path = '' as $$
  select case when m.is_story_reply then 'Replied to your story: ' else '' end
    || case m.message_type
      when 'text' then left(m.content, 120)
      when 'image' then 'Photo' when 'video' then 'Video'
      when 'audio' then 'Voice message' else 'Document' end;
$$;

-- Live -------------------------------------------------------------------------
-- stories:<user id> says that something changed, and nothing else.
create function private.notify_stories() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  owner uuid;
  person uuid;
begin
  if tg_table_name = 'story_views' then
    select s.user_id into person from public.stories s where s.id = new.story_id;
    perform realtime.send('{}'::jsonb, 'changed', 'stories:' || person, true);
    return null;
  end if;
  owner := case when tg_op = 'DELETE' then old.user_id else new.user_id end;
  for person in
    select owner union
    select case when f.user_one_id = owner then f.user_two_id else f.user_one_id end
    from public.friendships f where owner in (f.user_one_id, f.user_two_id)
  loop
    perform realtime.send('{}'::jsonb, 'changed', 'stories:' || person, true);
  end loop;
  return null;
end;
$$;
create trigger stories_notify after insert or delete on public.stories
  for each row execute function private.notify_stories();
create trigger story_views_notify after insert or update on public.story_views
  for each row execute function private.notify_stories();

create policy "Listen to own stories" on realtime.messages
  for select to authenticated
  using (extension = 'broadcast'
         and (select realtime.topic()) = 'stories:' || (select auth.uid())::text);

-- Files live at <owner id>/<story id>.<extension>. Private, like chat files.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('stories', 'stories', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create function private.can_open_story_file(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select split_part(path, '/', 1) = auth.uid()::text or exists (
    select 1 from public.stories s
    where s.path = can_open_story_file.path and private.can_see_story(s, auth.uid()));
$$;

create policy "Owners can upload story photos" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'stories'
              and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'
              and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "Friends can open story photos" on storage.objects
  for select to authenticated
  using (bucket_id = 'stories' and private.can_open_story_file(name));
create policy "Owners can delete story photos" on storage.objects
  for delete to authenticated
  using (bucket_id = 'stories'
         and (storage.foldername(name))[1] = (select auth.uid())::text);

-- For the same server job as list_abandoned_chat_media: photos without a story,
-- and photos of stories that ended a month ago.
create function public.list_old_story_media(max_rows int default 500)
returns table (path text)
language sql stable security definer set search_path = '' as $$
  select o.name from storage.objects o
  left join public.stories s on s.path = o.name
  where o.bucket_id = 'stories'
    and case when s.id is null then o.created_at < now() - interval '1 day'
             else s.expires_at < now() - interval '30 days' end
  order by o.created_at
  limit least(max_rows, 1000);
$$;

revoke execute on function
  private.can_see_story(public.stories, uuid), private.visible_story(uuid),
  private.story_json(public.stories, uuid), private.story_viewers(uuid),
  private.notify_stories(), private.can_open_story_file(text),
  private.push_words(public.messages)
from public, anon, authenticated;
grant execute on function private.can_open_story_file(text) to authenticated;
revoke execute on function
  public.get_stories(), public.get_story(uuid),
  public.post_story(uuid, text, int, text), public.delete_story(uuid),
  public.view_story(uuid), public.like_story(uuid, boolean),
  public.reply_to_story(uuid, uuid, uuid, text), public.list_old_story_media(int)
from public, anon, authenticated;
grant execute on function
  public.get_stories(), public.get_story(uuid),
  public.post_story(uuid, text, int, text), public.delete_story(uuid),
  public.view_story(uuid), public.like_story(uuid, boolean),
  public.reply_to_story(uuid, uuid, uuid, text)
to authenticated;
grant execute on function public.list_old_story_media(int) to service_role;
