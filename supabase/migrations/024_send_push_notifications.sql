-- Sends a notification for every new message, and lets people answer from it.
-- Does nothing until the two vault secrets exist: see NOTIFICATIONS_SETUP.md.
create extension if not exists pg_net with schema extensions;

-- A phone answers from its lock screen while the app is closed, so without a
-- session. Each notification therefore carries a key that can do one thing:
-- write in that conversation as the person it was sent to. Only a hash is kept.
-- Signing out removes the push token, and with it the keys of that device.
create table private.push_reply_keys (
  key_hash        bytea primary key,
  push_token_id   uuid not null references public.push_tokens (id) on delete cascade,
  user_id         uuid not null references public.profiles (id) on delete cascade,
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  -- The message the notification was about. Answering reads up to here.
  message_seq     bigint not null,
  expires_at      timestamptz not null default now() + interval '7 days'
);
create index push_reply_keys_token_idx on private.push_reply_keys (push_token_id);
create index push_reply_keys_user_idx on private.push_reply_keys (user_id);
create index push_reply_keys_chat_idx on private.push_reply_keys (conversation_id);
create index push_reply_keys_expiry_idx on private.push_reply_keys (expires_at);
alter table private.push_reply_keys enable row level security;
revoke all on private.push_reply_keys from public, anon, authenticated;

create function private.push_words(m public.messages) returns text
language sql stable set search_path = '' as $$
  select case m.message_type
    when 'text' then left(m.content, 120)
    when 'image' then 'Photo' when 'video' then 'Video'
    when 'audio' then 'Voice message' else 'Document' end;
$$;

-- As in 022, plus the time of the message and a reply key for each device.
drop function public.get_push_messages(uuid);
create function public.get_push_messages(message_id uuid)
returns table (token text, platform text, conversation_id uuid, title text,
               body text, sent_at timestamptz, reply_key text)
language sql volatile security definer set search_path = '' as $$
  with expired as (
    delete from private.push_reply_keys k where k.expires_at < now()
  ), target as materialized (
    select t.id as token_id, t.token, t.platform, t.user_id, m.conversation_id,
      m.seq, m.created_at, sender.display_name,
      case when s.notification_preview then private.push_words(m)
           else 'New message' end as words,
      replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '') as reply_key
    from public.messages m
    join public.profiles sender on sender.id = m.sender_id
    join public.conversation_members cm
      on cm.conversation_id = m.conversation_id and cm.user_id <> m.sender_id
    join public.user_settings s on s.user_id = cm.user_id
    join public.push_tokens t on t.user_id = cm.user_id
    where m.id = get_push_messages.message_id
      and m.deleted_for_everyone_at is null
      and s.notification_enabled and not cm.is_muted
      and cm.last_read_seq < m.seq
      and not private.is_blocked_between(cm.user_id, m.sender_id)
  ), saved as (
    insert into private.push_reply_keys
      (key_hash, push_token_id, user_id, conversation_id, message_seq)
    select sha256(convert_to(x.reply_key, 'UTF8')), x.token_id, x.user_id,
      x.conversation_id, x.seq
    from target x
  )
  select x.token, x.platform, x.conversation_id, x.display_name, x.words,
    x.created_at, x.reply_key
  from target x;
$$;

-- Safe to repeat with the same message_id, like send_message. All its rules
-- apply here too: blocks, friendship, length and pace.
create function public.reply_from_notification(
  reply_key text, message_id uuid, content text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  allowed private.push_reply_keys;
begin
  select k.* into allowed
  from private.push_reply_keys k
  -- A device that changed hands no longer speaks for its former owner.
  join public.push_tokens t on t.id = k.push_token_id and t.user_id = k.user_id
  where k.key_hash = sha256(convert_to(reply_from_notification.reply_key, 'UTF8'))
    and k.expires_at > now();
  if not found then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  -- Until this transaction ends, the caller is the owner of the key.
  perform set_config('request.jwt.claims',
    json_build_object('sub', allowed.user_id, 'role', 'authenticated')::text, true);
  perform public.send_message(
    reply_from_notification.message_id, allowed.conversation_id, 'text',
    reply_from_notification.content);
  perform public.mark_read(allowed.conversation_id, allowed.message_seq);
end;
$$;

-- The Edge Function asks this, so the password is kept in one place only.
create function public.is_push_secret(secret text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
begin
  -- Hashes, so the time this takes says nothing about the password.
  return exists (
    select 1 from vault.decrypted_secrets s
    where s.name = 'push_function_secret'
      and sha256(convert_to(s.decrypted_secret, 'UTF8'))
        = sha256(convert_to(is_push_secret.secret, 'UTF8')));
end;
$$;

-- Tells the Edge Function that a message arrived. pg_net sends it after the
-- transaction, in the background. A problem here never stops a message.
create function private.announce_message() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  address text;
  password text;
begin
  select s.decrypted_secret into address from vault.decrypted_secrets s
  where s.name = 'push_function_url';
  select s.decrypted_secret into password from vault.decrypted_secrets s
  where s.name = 'push_function_secret';
  if address is not null and password is not null then
    perform net.http_post(
      url := address,
      body := jsonb_build_object('message_id', new.id),
      headers := jsonb_build_object(
        'Content-Type', 'application/json', 'x-push-secret', password),
      timeout_milliseconds := 10000);
  end if;
  return null;
exception when others then
  raise warning 'push notification not queued: %', sqlerrm;
  return null;
end;
$$;
create trigger messages_announce after insert on public.messages
for each row when (new.message_type <> 'system')
execute function private.announce_message();

revoke execute on function private.announce_message(),
  private.push_words(public.messages) from public, anon, authenticated;
revoke execute on function public.get_push_messages(uuid),
  public.is_push_secret(text),
  public.reply_from_notification(text, uuid, text)
from public, anon, authenticated;
grant execute on function public.get_push_messages(uuid),
  public.is_push_secret(text) to service_role;
grant execute on function public.reply_from_notification(text, uuid, text)
  to anon, authenticated;
