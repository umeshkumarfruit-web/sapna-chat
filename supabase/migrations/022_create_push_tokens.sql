-- Push notifications, server side. Nothing is sent yet: that needs a Firebase
-- project and a server job. See NOTIFICATIONS_SETUP.md.
create table public.push_tokens (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles (id) on delete cascade,
  -- A device belongs to whoever signed in on it last.
  token      text not null unique check (char_length(token) between 20 and 4096),
  platform   text not null check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);
create index push_tokens_user_idx on public.push_tokens (user_id);
alter table public.push_tokens enable row level security;
revoke all on public.push_tokens from public, anon, authenticated;
grant select, delete on public.push_tokens to service_role;

create function public.register_push_token(token text, platform text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  insert into public.push_tokens as t (user_id, token, platform)
  values (me, register_push_token.token, register_push_token.platform)
  on conflict on constraint push_tokens_token_key
  do update set user_id = me, platform = excluded.platform, updated_at = now();
end;
$$;

create function public.remove_push_token(token text) returns void
language sql volatile security definer set search_path = '' as $$
  delete from public.push_tokens t
  where t.token = remove_push_token.token and t.user_id = auth.uid();
$$;

-- For the server job: whom to notify about a message, and with which words.
-- Respects mute, blocks, the notification switch and the preview switch.
create function public.get_push_messages(message_id uuid)
returns table (token text, platform text, conversation_id uuid, title text, body text)
language sql stable security definer set search_path = '' as $$
  select t.token, t.platform, m.conversation_id, sender.display_name,
    case when not s.notification_preview then 'New message' else
      case m.message_type
        when 'text' then left(m.content, 120)
        when 'image' then 'Photo' when 'video' then 'Video'
        when 'audio' then 'Voice message' else 'Document' end end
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
    and not private.is_blocked_between(cm.user_id, m.sender_id);
$$;

revoke execute on function public.register_push_token(text, text),
  public.remove_push_token(text), public.get_push_messages(uuid)
from public, anon, authenticated;
grant execute on function public.register_push_token(text, text),
  public.remove_push_token(text) to authenticated;
grant execute on function public.get_push_messages(uuid) to service_role;
