-- Every change to a pair of people goes through these functions. Each first
-- locks the pair, so two simultaneous actions run one after the other and the
-- second one sees what the first one did.

create function private.lock_pair(a uuid, b uuid) returns void
language sql volatile security definer set search_path = '' as $$
  select pg_advisory_xact_lock(
    hashtextextended(least(a, b)::text || greatest(a, b)::text, 0)
  );
$$;

create function private.require_user() returns uuid
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'not_authenticated';
  end if;
  return auth.uid();
end;
$$;

-- What the caller may know about people, and how they are connected. Leaves out
-- the caller, unfinished accounts and everyone who blocked the caller. Never
-- returns a phone number.
create function private.user_cards(target_ids uuid[])
returns table (
  id uuid, display_name text, username text, avatar_path text, bio text,
  relationship text, request_id uuid, can_see_presence boolean
)
language sql stable security definer set search_path = '' as $$
  select p.id, p.display_name, p.username,
         case when private.can_see_photo(p.id) then p.avatar_path end,
         case when b.id is null then p.bio else '' end,
         case when b.id is not null then 'blocked'
              when f.id is not null then 'friend'
              when r.sender_id = me.id then 'request_sent'
              when r.receiver_id = me.id then 'request_received'
              else 'none' end,
         r.id,
         private.can_see_presence(p.id)
  from (select auth.uid() as id) me
  join public.profiles p on p.id = any (target_ids) and p.id <> me.id
  left join public.blocked_users b
    on b.blocker_id = me.id and b.blocked_user_id = p.id
  left join public.friendships f
    on f.user_one_id = least(me.id, p.id) and f.user_two_id = greatest(me.id, p.id)
  left join public.friend_requests r
    on r.status = 'pending'
   and least(r.sender_id, r.receiver_id) = least(me.id, p.id)
   and greatest(r.sender_id, r.receiver_id) = greatest(me.id, p.id)
  where p.username is not null
    and not exists (
      select 1 from public.blocked_users x
      where x.blocker_id = p.id and x.blocked_user_id = me.id
    );
$$;

-- Reading ---------------------------------------------------------------------
-- Friends and open requests in one consistent answer.
create function public.get_connections()
returns table (
  id uuid, display_name text, username text, avatar_path text, bio text,
  relationship text, request_id uuid, can_see_presence boolean, since timestamptz
)
language sql stable security definer set search_path = '' as $$
  with links as (
    select case when f.user_one_id = auth.uid() then f.user_two_id
                else f.user_one_id end as other_id, f.created_at
    from public.friendships f
    where f.user_one_id = auth.uid() or f.user_two_id = auth.uid()
    union all
    select case when r.sender_id = auth.uid() then r.receiver_id
                else r.sender_id end, r.created_at
    from public.friend_requests r
    where r.status = 'pending'
      and (r.sender_id = auth.uid() or r.receiver_id = auth.uid())
  )
  select c.id, c.display_name, c.username, c.avatar_path, c.bio,
         c.relationship, c.request_id, c.can_see_presence, l.created_at
  from private.user_cards(array(select other_id from links)) c
  join links l on l.other_id = c.id;
$$;

-- Empty when the person does not exist, or blocked the caller.
create function public.get_user_profile(target uuid)
returns table (
  id uuid, display_name text, username text, avatar_path text, bio text,
  relationship text, request_id uuid, can_see_presence boolean
)
language sql stable security definer set search_path = '' as $$
  select * from private.user_cards(array[target]);
$$;

create function public.get_blocked_users()
returns table (
  id uuid, display_name text, username text, blocked_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select p.id, p.display_name, p.username, b.created_at
  from public.blocked_users b
  join public.profiles p on p.id = b.blocked_user_id
  where b.blocker_id = auth.uid();
$$;

-- Requests --------------------------------------------------------------------
-- Returns the id of the new request. A block gives the same answer as a person
-- who does not exist, so nobody learns that they were blocked.
create function public.send_friend_request(target uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  open_request public.friend_requests;
  new_id uuid;
begin
  if target is null or target = me then
    raise exception using errcode = 'P0001', message = 'user_unavailable';
  end if;
  if not exists (
    select 1 from public.profiles p where p.id = me and p.username is not null
  ) then
    raise exception using errcode = 'P0001', message = 'profile_incomplete';
  end if;

  perform private.lock_pair(me, target);

  if exists (
    select 1 from public.blocked_users b
    where b.blocker_id = me and b.blocked_user_id = target
  ) then
    raise exception using errcode = 'P0001', message = 'user_blocked';
  end if;
  if private.is_blocked_between(me, target) or not exists (
    select 1 from public.profiles p where p.id = target and p.username is not null
  ) then
    raise exception using errcode = 'P0001', message = 'user_unavailable';
  end if;
  if private.are_friends(me, target) then
    raise exception using errcode = 'P0001', message = 'already_friends';
  end if;

  select r.* into open_request from public.friend_requests r
  where r.status = 'pending'
    and least(r.sender_id, r.receiver_id) = least(me, target)
    and greatest(r.sender_id, r.receiver_id) = greatest(me, target);
  if found then
    raise exception using errcode = 'P0001', message =
      case when open_request.sender_id = me
           then 'request_pending' else 'request_received' end;
  end if;

  -- Slows down spam. Far above what a person needs in one day.
  if (select count(*) from public.friend_requests r
      where r.sender_id = me and r.created_at > now() - interval '1 day') >= 100 then
    raise exception using errcode = 'P0001', message = 'request_limit';
  end if;

  insert into public.friend_requests (sender_id, receiver_id)
  values (me, target) returning id into new_id;
  return new_id;
end;
$$;

-- Shared by accept, reject and cancel. A request that is missing, finished or
-- not the caller's to change always gives the same answer.
create function private.close_request(p_request_id uuid, p_status text)
returns public.friend_requests
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  request public.friend_requests;
begin
  select r.* into request from public.friend_requests r where r.id = p_request_id;
  if found then
    perform private.lock_pair(request.sender_id, request.receiver_id);
    update public.friend_requests r set status = p_status
    where r.id = p_request_id
      and r.status = 'pending'
      and me = case when p_status = 'cancelled' then r.sender_id
                    else r.receiver_id end
    returning r.* into request;
  end if;
  if not found then
    raise exception using errcode = 'P0001', message = 'request_unavailable';
  end if;
  return request;
end;
$$;

create function public.accept_friend_request(request_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  request public.friend_requests := private.close_request(request_id, 'accepted');
begin
  insert into public.friendships (user_one_id, user_two_id)
  values (least(request.sender_id, request.receiver_id),
          greatest(request.sender_id, request.receiver_id))
  on conflict (user_one_id, user_two_id) do nothing;
end;
$$;

create function public.reject_friend_request(request_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.close_request(request_id, 'rejected');
end;
$$;

create function public.cancel_friend_request(request_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.close_request(request_id, 'cancelled');
end;
$$;

-- Friends and blocks -----------------------------------------------------------
-- Removing, blocking and unblocking twice is harmless.
create function public.remove_friend(target uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  perform private.lock_pair(me, target);
  delete from public.friendships f
  where f.user_one_id = least(me, target) and f.user_two_id = greatest(me, target);
end;
$$;

create function public.block_user(target uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  if target is null or target = me or not exists (
    select 1 from public.profiles p where p.id = target and p.username is not null
  ) then
    raise exception using errcode = 'P0001', message = 'user_unavailable';
  end if;
  perform private.lock_pair(me, target);
  insert into public.blocked_users (blocker_id, blocked_user_id)
  values (me, target) on conflict (blocker_id, blocked_user_id) do nothing;
  delete from public.friendships f
  where f.user_one_id = least(me, target) and f.user_two_id = greatest(me, target);
  update public.friend_requests r set status = 'cancelled'
  where r.status = 'pending'
    and least(r.sender_id, r.receiver_id) = least(me, target)
    and greatest(r.sender_id, r.receiver_id) = greatest(me, target);
end;
$$;

create function public.unblock_user(target uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
begin
  perform private.lock_pair(me, target);
  delete from public.blocked_users b
  where b.blocker_id = me and b.blocked_user_id = target;
end;
$$;

-- Who may run what --------------------------------------------------------------
revoke execute on function
  private.lock_pair(uuid, uuid),
  private.require_user(),
  private.user_cards(uuid[]),
  private.close_request(uuid, text)
from public, anon, authenticated;

revoke execute on function
  public.get_connections(),
  public.get_user_profile(uuid),
  public.get_blocked_users(),
  public.send_friend_request(uuid),
  public.accept_friend_request(uuid),
  public.reject_friend_request(uuid),
  public.cancel_friend_request(uuid),
  public.remove_friend(uuid),
  public.block_user(uuid),
  public.unblock_user(uuid)
from public, anon;

grant execute on function
  public.get_connections(),
  public.get_user_profile(uuid),
  public.get_blocked_users(),
  public.send_friend_request(uuid),
  public.accept_friend_request(uuid),
  public.reject_friend_request(uuid),
  public.cancel_friend_request(uuid),
  public.remove_friend(uuid),
  public.block_user(uuid),
  public.unblock_user(uuid)
to authenticated;
