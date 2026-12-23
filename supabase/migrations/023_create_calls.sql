-- One-to-one audio and video calls between friends. The database decides who
-- may call whom and what became of a call. Sound and picture travel directly
-- between the two devices and never pass through here.
create table public.calls (
  id uuid primary key,
  caller_id uuid not null references public.profiles (id) on delete cascade,
  callee_id uuid not null references public.profiles (id) on delete cascade,
  call_type text not null check (call_type in ('audio', 'video')),
  -- missed: ended before anyone answered, by the caller or by time.
  status text not null default 'ringing'
    check (status in ('ringing', 'active', 'ended', 'missed', 'declined', 'busy')),
  created_at timestamptz not null default now(),
  answered_at timestamptz,
  ended_at timestamptz,
  -- Last sign of life of each side.
  caller_seen_at timestamptz not null default now(),
  callee_seen_at timestamptz,
  hidden_for_caller boolean not null default false,
  hidden_for_callee boolean not null default false,
  check (caller_id <> callee_id),
  check ((status in ('ringing', 'active')) = (ended_at is null))
);
create index calls_caller_idx on public.calls (caller_id, created_at desc);
create index calls_callee_idx on public.calls (callee_id, created_at desc);
create index calls_live_idx on public.calls (status) where ended_at is null;

-- Like the chat tables: no direct access, functions only.
alter table public.calls enable row level security;
revoke all on public.calls from anon, authenticated;
grant select, insert, update, delete on public.calls to service_role;

-- A phone that lost power cannot hang up. Ringing ends after a minute, a call
-- after a minute without a sign of life from one of the two.
create function private.close_stale_calls(p_users uuid[]) returns void
language sql volatile security definer set search_path = '' as $$
  update public.calls c
  set status = case when c.status = 'ringing' then 'missed' else 'ended' end,
      ended_at = case when c.status = 'ringing' then c.created_at + interval '60 seconds'
                      else greatest(least(c.caller_seen_at, c.callee_seen_at), c.answered_at) end
  where c.ended_at is null
    and (c.caller_id = any (p_users) or c.callee_id = any (p_users))
    and case when c.status = 'ringing' then c.created_at
             else least(c.caller_seen_at, c.callee_seen_at) end
        < now() - interval '60 seconds';
$$;

create function private.call_json(c public.calls, me uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', c.id, 'type', c.call_type, 'status', c.status,
    'is_caller', c.caller_id = me, 'peer_id', p.id,
    'created_at', c.created_at, 'answered_at', c.answered_at, 'ended_at', c.ended_at,
    'can_call', private.are_friends(me, p.id) and not private.is_blocked_between(me, p.id),
    -- Someone who blocked the caller becomes nameless, as everywhere else.
    'peer', (select to_jsonb(x) from public.get_public_profiles(array[p.id]) x)
  )
  from (select case when c.caller_id = me then c.callee_id else c.caller_id end as id) p;
$$;

-- The caller's own call, or one they are called with. Locked for a change.
create function private.open_call(p_call uuid) returns public.calls
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls;
begin
  select c.* into found_call from public.calls c
  where c.id = p_call and me in (c.caller_id, c.callee_id) for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  return found_call;
end;
$$;

-- The app makes the id, so asking again after a lost answer rings only once.
create function public.start_call(call_id uuid, target uuid, kind text)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  made public.calls;
  is_busy boolean;
begin
  if call_id is null or target is null or kind is null or kind not in ('audio', 'video') then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  perform private.lock_pair(me, target);
  if not private.are_friends(me, target) or private.is_blocked_between(me, target) then
    raise exception using errcode = 'P0001', message = 'calling_unavailable';
  end if;
  -- Always in the same order, so two people calling each other cannot deadlock.
  perform pg_advisory_xact_lock(hashtextextended('call:' || least(me, target), 0));
  perform pg_advisory_xact_lock(hashtextextended('call:' || greatest(me, target), 0));

  select c.* into made from public.calls c where c.id = call_id;
  if found then
    if made.caller_id <> me then
      raise exception using errcode = 'P0001', message = 'call_unavailable';
    end if;
    return private.call_json(made, me);
  end if;

  perform private.close_stale_calls(array[me, target]);
  if exists (select 1 from public.calls c
             where c.ended_at is null and me in (c.caller_id, c.callee_id)) then
    raise exception using errcode = 'P0001', message = 'already_calling';
  end if;
  if (select count(*) from public.calls c
      where c.caller_id = me and c.created_at > now() - interval '10 minutes') >= 30 then
    raise exception using errcode = 'P0001', message = 'call_limit';
  end if;
  is_busy := exists (select 1 from public.calls c
                     where c.ended_at is null and target in (c.caller_id, c.callee_id));
  insert into public.calls (id, caller_id, callee_id, call_type, status, ended_at)
  values (call_id, me, target, kind,
          case when is_busy then 'busy' else 'ringing' end,
          case when is_busy then now() end)
  returning * into made;
  return private.call_json(made, me);
end;
$$;

-- Only one device can answer. The others get call_unavailable.
create function public.accept_call(call_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls := private.open_call(call_id);
begin
  if found_call.callee_id <> me or found_call.status <> 'ringing'
     or found_call.created_at < now() - interval '60 seconds'
     or not private.are_friends(found_call.caller_id, me) then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  update public.calls c
  set status = 'active', answered_at = now(), caller_seen_at = now(), callee_seen_at = now()
  where c.id = call_id returning * into found_call;
  return private.call_json(found_call, me);
end;
$$;

-- Hangs up, declines or gives up, whichever fits. Harmless on an ended call.
create function public.end_call(call_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls := private.open_call(call_id);
begin
  if found_call.ended_at is null then
    update public.calls c
    set status = case when c.status = 'active' then 'ended'
                      when c.callee_id = me then 'declined' else 'missed' end,
        ended_at = now()
    where c.id = call_id returning * into found_call;
  end if;
  return private.call_json(found_call, me);
end;
$$;

-- Sent every 20 seconds during a call. The answer also tells a device that
-- missed the signal that the call is over.
create function public.keep_call_alive(call_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls := private.open_call(call_id);
begin
  if found_call.status = 'active' then
    update public.calls c
    set caller_seen_at = case when c.caller_id = me then now() else c.caller_seen_at end,
        callee_seen_at = case when c.callee_id = me then now() else c.callee_seen_at end
    where c.id = call_id returning * into found_call;
  end if;
  return private.call_json(found_call, me);
end;
$$;

create function public.get_call(call_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select private.call_json(c, auth.uid()) from public.calls c
  where c.id = call_id and auth.uid() in (c.caller_id, c.callee_id);
$$;

-- What rings for the caller right now, for a device that just connected.
create function public.get_ringing_call() returns jsonb
language sql stable security definer set search_path = '' as $$
  select private.call_json(c, auth.uid()) from public.calls c
  where c.callee_id = auth.uid() and c.status = 'ringing'
    and c.created_at > now() - interval '60 seconds'
  order by c.created_at desc limit 1;
$$;

create function public.get_calls(before_time timestamptz default null, page_size int default 50)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  perform private.close_stale_calls(array[me]);
  return coalesce((
    select jsonb_agg(private.call_json(c, me) order by c.created_at desc, c.id)
    from (select x.* from public.calls x
          where x.ended_at is not null
            and ((x.caller_id = me and not x.hidden_for_caller)
              or (x.callee_id = me and not x.hidden_for_callee))
            and (before_time is null or x.created_at < before_time)
          order by x.created_at desc, x.id
          limit least(greatest(coalesce(page_size, 50), 1), 100)) c
  ), '[]'::jsonb);
end;
$$;

-- For the caller only. The other person keeps their list.
create function public.clear_calls() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  update public.calls c
  set hidden_for_caller = c.hidden_for_caller or c.caller_id = me,
      hidden_for_callee = c.hidden_for_callee or c.callee_id = me
  where c.ended_at is not null and me in (c.caller_id, c.callee_id);
end;
$$;

-- An unfriend or a block, which also unfriends, hangs up.
create function private.end_calls_of_pair() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.calls c
  set status = case when c.status = 'active' then 'ended' else 'missed' end, ended_at = now()
  where c.ended_at is null
    and ((c.caller_id = old.user_one_id and c.callee_id = old.user_two_id)
      or (c.caller_id = old.user_two_id and c.callee_id = old.user_one_id));
  return null;
end;
$$;
create trigger friendships_end_calls
  after delete on public.friendships
  for each row execute function private.end_calls_of_pair();

-- Realtime ---------------------------------------------------------------------
-- calls:<user id> says which call changed, and nothing else.
create function private.notify_call() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform realtime.send(jsonb_build_object('call_id', new.id), 'changed',
                        'calls:' || new.caller_id, true);
  perform realtime.send(jsonb_build_object('call_id', new.id), 'changed',
                        'calls:' || new.callee_id, true);
  return null;
end;
$$;
create trigger calls_started_notify
  after insert on public.calls
  for each row execute function private.notify_call();
create trigger calls_changed_notify
  after update of status on public.calls
  for each row when (new.status <> old.status)
  execute function private.notify_call();

-- call:<call id> carries what the two devices need to find each other. It is
-- open only while the call is, and never stored by the app.
create function private.can_signal_here() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.calls c
    where 'call:' || c.id = realtime.topic()
      and auth.uid() in (c.caller_id, c.callee_id)
      and c.ended_at is null
      and private.are_friends(c.caller_id, c.callee_id)
      and not private.is_blocked_between(c.caller_id, c.callee_id)
  );
$$;

create policy "Listen to own calls" on realtime.messages
  for select to authenticated
  using (extension = 'broadcast'
         and (select realtime.topic()) = 'calls:' || (select auth.uid())::text);
create policy "Hear call signals" on realtime.messages
  for select to authenticated
  using (extension = 'broadcast' and (select private.can_signal_here()));
create policy "Send call signals" on realtime.messages
  for insert to authenticated
  with check (extension = 'broadcast' and (select private.can_signal_here()));

revoke execute on function
  private.close_stale_calls(uuid[]), private.call_json(public.calls, uuid),
  private.open_call(uuid), private.end_calls_of_pair(), private.notify_call(),
  private.can_signal_here(),
  public.start_call(uuid, uuid, text), public.accept_call(uuid), public.end_call(uuid),
  public.keep_call_alive(uuid), public.get_call(uuid), public.get_ringing_call(),
  public.get_calls(timestamptz, int), public.clear_calls()
from public, anon, authenticated;
grant execute on function
  private.can_signal_here(),
  public.start_call(uuid, uuid, text), public.accept_call(uuid), public.end_call(uuid),
  public.keep_call_alive(uuid), public.get_call(uuid), public.get_ringing_call(),
  public.get_calls(timestamptz, int), public.clear_calls()
to authenticated;
