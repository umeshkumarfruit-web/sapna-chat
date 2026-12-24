-- More people in a call. Everyone in it can add a friend of theirs, up to four
-- people. The call goes on until fewer than two are left.
create table public.call_members (
  call_id    uuid not null references public.calls (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  -- Order of joining: 0 placed the call, 1 was called, others were added. Of
  -- two devices, the one with the lower number starts their connection.
  position   int not null,
  invited_by uuid references public.profiles (id) on delete set null,
  status     text not null
    check (status in ('ringing', 'active', 'ended', 'missed', 'declined')),
  invited_at timestamptz not null default now(),
  joined_at  timestamptz,
  left_at    timestamptz,
  -- Last sign of life.
  seen_at    timestamptz not null default now(),
  is_hidden  boolean not null default false,
  primary key (call_id, user_id),
  unique (call_id, position),
  check ((status in ('ringing', 'active')) = (left_at is null))
);
create index call_members_history_idx on public.call_members (user_id, invited_at desc);
-- Nobody is in two calls. Also holds when two requests race.
create unique index call_members_one_live_call
  on public.call_members (user_id) where left_at is null;
create index call_members_invites_idx on public.call_members (invited_by, invited_at);

alter table public.call_members enable row level security;
revoke all on public.call_members from anon, authenticated;
grant select, insert, update, delete on public.call_members to service_role;

-- Calls so far. A call that runs during this change is over.
update public.calls c
set status = case when c.status = 'active' then 'ended' else 'missed' end, ended_at = now()
where c.ended_at is null;
insert into public.call_members
  (call_id, user_id, position, invited_by, status, invited_at, joined_at, left_at, seen_at, is_hidden)
select c.id, c.caller_id, 0, null, 'ended', c.created_at, c.created_at, c.ended_at,
       c.caller_seen_at, c.hidden_for_caller
from public.calls c
union all
select c.id, c.callee_id, 1, c.caller_id,
       case when c.answered_at is not null then 'ended'
            when c.status = 'declined' then 'declined' else 'missed' end,
       c.created_at, c.answered_at, c.ended_at,
       coalesce(c.callee_seen_at, c.created_at), c.hidden_for_callee
from public.calls c;
alter table public.calls
  drop column caller_seen_at, drop column callee_seen_at,
  drop column hidden_for_caller, drop column hidden_for_callee;

-- Ends the call when nobody is left to talk to. Call it with the call locked.
create function private.settle_call(p_call uuid, p_at timestamptz) returns void
language plpgsql security definer set search_path = '' as $$
declare
  talking int;
  ringing int;
begin
  select count(*) filter (where m.status = 'active'),
         count(*) filter (where m.status = 'ringing')
  into talking, ringing
  from public.call_members m where m.call_id = p_call;
  if talking > 1 or (talking = 1 and ringing > 0) then
    return;
  end if;
  update public.calls c
  set status = case when c.answered_at is not null then 'ended'
                    when exists (select 1 from public.call_members m
                                 where m.call_id = p_call and m.status = 'declined')
                    then 'declined' else 'missed' end,
      ended_at = greatest(p_at, c.answered_at)
  where c.id = p_call and c.ended_at is null;
  update public.call_members m
  set status = case when m.status = 'active' then 'ended' else 'missed' end,
      left_at = greatest(p_at, m.joined_at)
  where m.call_id = p_call and m.left_at is null;
end;
$$;

-- A phone that lost power cannot hang up. Ringing ends after a minute, and so
-- does taking part without a sign of life.
create function private.close_stale_call(p_call uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  gone record;
begin
  perform 1 from public.calls c where c.id = p_call and c.ended_at is null for update;
  if not found then return; end if;
  for gone in
    select m.user_id, m.status,
           case when m.status = 'ringing' then m.invited_at + interval '60 seconds'
                else greatest(m.seen_at, m.joined_at) end as at
    from public.call_members m
    where m.call_id = p_call and m.left_at is null
      and case when m.status = 'ringing' then m.invited_at else m.seen_at end
          < now() - interval '60 seconds'
    -- Who rings first: their silence decides what became of the call.
    order by m.status = 'ringing' desc, 3
  loop
    update public.call_members m
    set status = case when gone.status = 'ringing' then 'missed' else 'ended' end,
        left_at = gone.at
    where m.call_id = p_call and m.user_id = gone.user_id and m.left_at is null;
    perform private.settle_call(p_call, gone.at);
  end loop;
end;
$$;

create or replace function private.close_stale_calls(p_users uuid[]) returns void
language plpgsql volatile security definer set search_path = '' as $$
declare
  found_id uuid;
begin
  -- Always in the same order, so two requests cannot block each other.
  for found_id in
    select m.call_id from public.call_members m
    where m.left_at is null and m.user_id = any (p_users) order by m.call_id
  loop
    perform private.close_stale_call(found_id);
  end loop;
end;
$$;

-- As one person sees the call: over once they left, even if others go on.
create or replace function private.call_json(c public.calls, me uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', c.id, 'type', c.call_type,
    'status', case
      when mine.status = 'ringing' then 'ringing'
      when mine.status = 'active' or c.status = 'busy' then c.status
      when mine.position = 0 and c.ended_at is not null then c.status
      else mine.status end,
    'is_caller', mine.position = 0, 'position', mine.position,
    'peer_id', p.id,
    'created_at', mine.invited_at,
    'answered_at', case when mine.position < 2 then c.answered_at else mine.joined_at end,
    'joined_at', mine.joined_at, 'ended_at', mine.left_at,
    'can_call', private.are_friends(me, p.id) and not private.is_blocked_between(me, p.id),
    -- Someone who blocked the caller becomes nameless, as everywhere else.
    'peer', (select to_jsonb(x) from public.get_public_profiles(array[p.id]) x),
    'members', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', o.user_id, 'status', o.status, 'position', o.position,
        'joined_at', o.joined_at,
        'peer', (select to_jsonb(x) from public.get_public_profiles(array[o.user_id]) x)
      ) order by o.position), '[]'::jsonb)
      from public.call_members o where o.call_id = c.id and o.user_id <> me)
  )
  from public.call_members mine
  cross join lateral (
    select case mine.position when 0 then c.callee_id when 1 then c.caller_id
                else coalesce(mine.invited_by, c.caller_id) end as id) p
  where mine.call_id = c.id and mine.user_id = me;
$$;

create or replace function private.open_call(p_call uuid) returns public.calls
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls;
begin
  select c.* into found_call from public.calls c
  where c.id = p_call and exists (select 1 from public.call_members m
                                  where m.call_id = c.id and m.user_id = me)
  for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  return found_call;
end;
$$;

-- The app makes the id, so asking again after a lost answer rings only once.
create or replace function public.start_call(call_id uuid, target uuid, kind text)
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
  if exists (select 1 from public.call_members m
             where m.left_at is null and m.user_id = me) then
    raise exception using errcode = 'P0001', message = 'already_calling';
  end if;
  if (select count(*) from public.calls c
      where c.caller_id = me and c.created_at > now() - interval '10 minutes') >= 30 then
    raise exception using errcode = 'P0001', message = 'call_limit';
  end if;
  is_busy := exists (select 1 from public.call_members m
                     where m.left_at is null and m.user_id = target);
  insert into public.calls (id, caller_id, callee_id, call_type, status, ended_at)
  values (call_id, me, target, kind,
          case when is_busy then 'busy' else 'ringing' end,
          case when is_busy then now() end)
  returning * into made;
  insert into public.call_members
    (call_id, user_id, position, invited_by, status, joined_at, left_at)
  values
    (made.id, me, 0, null, case when is_busy then 'ended' else 'active' end,
     now(), made.ended_at),
    (made.id, target, 1, me, case when is_busy then 'missed' else 'ringing' end,
     null, made.ended_at);
  return private.call_json(made, me);
end;
$$;

-- Adds a friend to a running call. The others need not know them, but nobody
-- meets someone they blocked.
create function public.invite_to_call(call_id uuid, target uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls;
begin
  if target is null or target = me or not private.are_friends(me, target) then
    raise exception using errcode = 'P0001', message = 'calling_unavailable';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('call:' || target, 0));
  perform private.close_stale_calls(array[me, target]);
  found_call := private.open_call(call_id);
  if found_call.status <> 'active' or not exists (
    select 1 from public.call_members m
    where m.call_id = found_call.id and m.user_id = me and m.status = 'active') then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  if exists (select 1 from public.call_members m
             where m.call_id = found_call.id and m.user_id = target and m.left_at is null) then
    return private.call_json(found_call, me);
  end if;
  if exists (select 1 from public.call_members m
             where m.call_id = found_call.id and m.left_at is null
               and private.is_blocked_between(m.user_id, target)) then
    raise exception using errcode = 'P0001', message = 'calling_unavailable';
  end if;
  if (select count(*) from public.call_members m
      where m.call_id = found_call.id and m.left_at is null) >= 4 then
    raise exception using errcode = 'P0001', message = 'call_full';
  end if;
  if exists (select 1 from public.call_members m
             where m.user_id = target and m.left_at is null) then
    raise exception using errcode = 'P0001', message = 'person_busy';
  end if;
  if (select count(*) from public.call_members m
      where m.invited_by = me and m.invited_at > now() - interval '10 minutes') >= 30 then
    raise exception using errcode = 'P0001', message = 'call_limit';
  end if;
  insert into public.call_members as m (call_id, user_id, position, invited_by, status)
  values (found_call.id, target,
          (select max(x.position) + 1 from public.call_members x
           where x.call_id = found_call.id), me, 'ringing')
  -- Someone who left comes back.
  on conflict on constraint call_members_pkey do update
  set status = 'ringing', invited_by = me, invited_at = now(), joined_at = null,
      left_at = null, seen_at = now(), is_hidden = false;
  return private.call_json(found_call, me);
end;
$$;

-- Only one device can answer. The others get call_unavailable.
create or replace function public.accept_call(call_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls := private.open_call(call_id);
begin
  if found_call.ended_at is not null or not exists (
    select 1 from public.call_members m
    where m.call_id = found_call.id and m.user_id = me and m.status = 'ringing'
      and m.invited_at >= now() - interval '60 seconds'
      and private.are_friends(m.invited_by, me)
  ) or exists (
    select 1 from public.call_members m
    where m.call_id = found_call.id and m.user_id <> me and m.left_at is null
      and private.is_blocked_between(m.user_id, me)
  ) then
    raise exception using errcode = 'P0001', message = 'call_unavailable';
  end if;
  -- clock_timestamp: a new value each time someone comes back.
  update public.call_members m
  set status = 'active', joined_at = clock_timestamp(), seen_at = now()
  where m.call_id = found_call.id and m.user_id = me;
  if found_call.status = 'ringing' then
    update public.call_members m set seen_at = now()
    where m.call_id = found_call.id and m.status = 'active';
    update public.calls c set status = 'active', answered_at = now()
    where c.id = found_call.id returning * into found_call;
  end if;
  return private.call_json(found_call, me);
end;
$$;

-- Hangs up, declines or gives up, whichever fits. Harmless on an ended call.
create or replace function public.end_call(call_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls := private.open_call(call_id);
begin
  update public.call_members m
  set status = case when m.status = 'active' then 'ended' else 'declined' end,
      left_at = greatest(now(), m.joined_at)
  where m.call_id = found_call.id and m.user_id = me and m.left_at is null;
  if found then
    perform private.settle_call(found_call.id, now());
    select c.* into found_call from public.calls c where c.id = found_call.id;
  end if;
  return private.call_json(found_call, me);
end;
$$;

-- Sent every 20 seconds during a call. The answer also tells a device that
-- missed the signal who is still there.
create or replace function public.keep_call_alive(call_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  found_call public.calls := private.open_call(call_id);
begin
  if found_call.status = 'active' then
    update public.call_members m set seen_at = now()
    where m.call_id = found_call.id and m.user_id = me and m.status = 'active';
    perform private.close_stale_call(found_call.id);
    select c.* into found_call from public.calls c where c.id = found_call.id;
  end if;
  return private.call_json(found_call, me);
end;
$$;

create or replace function public.get_call(call_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select private.call_json(c, auth.uid()) from public.calls c
  where c.id = call_id and exists (
    select 1 from public.call_members m
    where m.call_id = c.id and m.user_id = auth.uid());
$$;

create or replace function public.get_ringing_call() returns jsonb
language sql stable security definer set search_path = '' as $$
  select private.call_json(c, auth.uid())
  from public.call_members m join public.calls c on c.id = m.call_id
  where m.user_id = auth.uid() and m.status = 'ringing'
    and m.invited_at > now() - interval '60 seconds'
  limit 1;
$$;

create or replace function public.get_calls(before_time timestamptz default null, page_size int default 50)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  perform private.close_stale_calls(array[me]);
  return coalesce((
    select jsonb_agg(private.call_json(c, me) order by x.invited_at desc, c.id)
    from (select m.call_id, m.invited_at from public.call_members m
          where m.user_id = me and m.left_at is not null and not m.is_hidden
            and (before_time is null or m.invited_at < before_time)
          order by m.invited_at desc, m.call_id
          limit least(greatest(coalesce(page_size, 50), 1), 100)) x
    join public.calls c on c.id = x.call_id
  ), '[]'::jsonb);
end;
$$;

create or replace function public.clear_calls() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  update public.call_members m set is_hidden = true
  where m.user_id = me and m.left_at is not null and not m.is_hidden;
end;
$$;

-- An unfriend or a block, which also unfriends, separates the two: whoever did
-- it leaves the call. With only two people that ends it.
create or replace function private.end_calls_of_pair() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  shared uuid;
begin
  select a.call_id into shared
  from public.call_members a join public.call_members b on b.call_id = a.call_id
  where a.user_id = old.user_one_id and a.left_at is null
    and b.user_id = old.user_two_id and b.left_at is null;
  if shared is null then return null; end if;
  perform 1 from public.calls c where c.id = shared for update;
  update public.call_members m
  set status = case when m.status = 'active' then 'ended' else 'missed' end,
      left_at = greatest(now(), m.joined_at)
  where m.call_id = shared and m.left_at is null
    and m.user_id in (old.user_one_id, old.user_two_id)
    and (m.user_id = auth.uid()
         or coalesce(auth.uid() not in (old.user_one_id, old.user_two_id), true));
  perform private.settle_call(shared, now());
  return null;
end;
$$;

-- Realtime ---------------------------------------------------------------------
drop trigger calls_started_notify on public.calls;
drop trigger calls_changed_notify on public.calls;
create or replace function private.notify_call() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform realtime.send(jsonb_build_object('call_id', new.call_id), 'changed',
                        'calls:' || m.user_id, true)
  from public.call_members m
  where m.call_id = new.call_id
    -- The person themselves, and everyone who is in the call.
    and (m.user_id = new.user_id or m.left_at is null);
  return null;
end;
$$;
create trigger call_members_added_notify
  after insert on public.call_members
  -- Whoever places the call knows.
  for each row when (new.position > 0) execute function private.notify_call();
create trigger call_members_changed_notify
  after update of status on public.call_members
  for each row when (new.status <> old.status)
  execute function private.notify_call();

-- Only those who take part, and only while they do.
create or replace function private.can_signal_here() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.call_members m
    where 'call:' || m.call_id = realtime.topic()
      and m.user_id = auth.uid() and m.left_at is null
  );
$$;

revoke execute on function
  private.settle_call(uuid, timestamptz), private.close_stale_call(uuid),
  public.invite_to_call(uuid, uuid)
from public, anon, authenticated;
grant execute on function public.invite_to_call(uuid, uuid) to authenticated;
