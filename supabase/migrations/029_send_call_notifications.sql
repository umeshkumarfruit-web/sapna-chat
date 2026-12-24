-- Rings a phone whose app is closed, stops it again, and lets people decline
-- without opening the app. Uses the function and the secrets of 024.

-- Like the reply keys of 024. Such a key can only decline one call.
create table private.push_call_keys (
  key_hash      bytea primary key,
  push_token_id uuid not null references public.push_tokens (id) on delete cascade,
  user_id       uuid not null references public.profiles (id) on delete cascade,
  call_id       uuid not null references public.calls (id) on delete cascade,
  expires_at    timestamptz not null default now() + interval '2 minutes'
);
create index push_call_keys_token_idx on private.push_call_keys (push_token_id);
create index push_call_keys_user_idx on private.push_call_keys (user_id);
create index push_call_keys_call_idx on private.push_call_keys (call_id);
create index push_call_keys_expiry_idx on private.push_call_keys (expires_at);
alter table private.push_call_keys enable row level security;
revoke all on private.push_call_keys from public, anon, authenticated;

-- What to tell the devices of one person about one call, as it is now: a push
-- that was held up must not ring for a call that is over.
create function public.get_call_pushes(call_id uuid, user_id uuid)
returns table (token text, call_type text, title text,
               sent_at timestamptz, is_ringing boolean, call_key text)
language sql volatile security definer set search_path = '' as $$
  with expired as (
    delete from private.push_call_keys k where k.expires_at < now()
  ), target as materialized (
    select t.id as token_id, t.token, m.call_id, m.user_id, c.call_type,
      caller.display_name, m.invited_at,
      m.status = 'ringing' and m.invited_at > now() - interval '60 seconds' as is_ringing,
      replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '') as call_key
    from public.call_members m
    join public.calls c on c.id = m.call_id
    join public.profiles caller on caller.id = m.invited_by
    join public.user_settings s on s.user_id = m.user_id
    join public.push_tokens t on t.user_id = m.user_id
    where m.call_id = get_call_pushes.call_id and m.user_id = get_call_pushes.user_id
      and s.notification_enabled
  ), saved as (
    insert into private.push_call_keys (key_hash, push_token_id, user_id, call_id)
    select sha256(convert_to(x.call_key, 'UTF8')), x.token_id, x.user_id, x.call_id
    from target x where x.is_ringing
  )
  select x.token, x.call_type, x.display_name, x.invited_at, x.is_ringing,
    case when x.is_ringing then x.call_key end
  from target x;
$$;

-- Never hangs up: once the call was answered, this does nothing.
create function public.decline_from_notification(call_key text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  allowed private.push_call_keys;
begin
  select k.* into allowed
  from private.push_call_keys k
  -- A device that changed hands no longer speaks for its former owner.
  join public.push_tokens t on t.id = k.push_token_id and t.user_id = k.user_id
  where k.key_hash = sha256(convert_to(decline_from_notification.call_key, 'UTF8'))
    and k.expires_at > now();
  if not found then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  perform 1 from public.calls c where c.id = allowed.call_id for update;
  if exists (select 1 from public.call_members m
             where m.call_id = allowed.call_id and m.user_id = allowed.user_id
               and m.status = 'ringing') then
    -- Until this transaction ends, the caller is the owner of the key.
    perform set_config('request.jwt.claims',
      json_build_object('sub', allowed.user_id, 'role', 'authenticated')::text, true);
    perform public.end_call(allowed.call_id);
  end if;
end;
$$;

-- As announce_message in 024. A problem here never stops a call.
create function private.announce_call() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  address text;
  password text;
begin
  if not exists (select 1 from public.push_tokens t where t.user_id = new.user_id) then
    return null;
  end if;
  select s.decrypted_secret into address from vault.decrypted_secrets s
  where s.name = 'push_function_url';
  select s.decrypted_secret into password from vault.decrypted_secrets s
  where s.name = 'push_function_secret';
  if address is not null and password is not null then
    perform net.http_post(
      url := address,
      body := jsonb_build_object('call_id', new.call_id, 'user_id', new.user_id),
      headers := jsonb_build_object(
        'Content-Type', 'application/json', 'x-push-secret', password),
      timeout_milliseconds := 10000);
  end if;
  return null;
exception when others then
  raise warning 'call notification not queued: %', sqlerrm;
  return null;
end;
$$;
create trigger call_members_added_announce after insert on public.call_members
  for each row when (new.status = 'ringing')
  execute function private.announce_call();
-- Someone rings again, or the ringing ended.
create trigger call_members_changed_announce
  after update of status on public.call_members
  for each row when (new.status <> old.status and 'ringing' in (new.status, old.status))
  execute function private.announce_call();

revoke execute on function private.announce_call(),
  public.get_call_pushes(uuid, uuid), public.decline_from_notification(text)
from public, anon, authenticated;
grant execute on function public.get_call_pushes(uuid, uuid) to service_role;
grant execute on function public.decline_from_notification(text) to anon, authenticated;
