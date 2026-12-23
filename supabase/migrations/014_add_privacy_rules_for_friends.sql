-- Off until the owner turns it on.
alter table public.user_settings
  add column phone_discoverable boolean not null default false;
grant update (phone_discoverable) on public.user_settings to authenticated;

-- Helpers. Only other database functions may run them.
create function private.are_friends(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.friendships f
    where f.user_one_id = least(a, b) and f.user_two_id = greatest(a, b)
  );
$$;

create function private.is_blocked_between(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.blocked_users x
    where (x.blocker_id = a and x.blocked_user_id = b)
       or (x.blocker_id = b and x.blocked_user_id = a)
  );
$$;

-- Applies an everyone / contacts / nobody choice to the caller.
create function private.audience_includes_me(audience text, owner_id uuid)
returns boolean
language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (
    owner_id = auth.uid()
    or (
      (audience = 'everyone'
        or (audience = 'contacts' and private.are_friends(owner_id, auth.uid())))
      and not private.is_blocked_between(owner_id, auth.uid())
    )
  );
$$;

create function private.can_see_photo(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select private.audience_includes_me(s.profile_photo_visibility, target)
    from public.user_settings s where s.user_id = target
  ), false);
$$;

revoke execute on function
  private.are_friends(uuid, uuid),
  private.is_blocked_between(uuid, uuid),
  private.audience_includes_me(text, uuid),
  private.can_see_photo(uuid)
from public, anon, authenticated;

-- "My contacts" now means friends, and a block hides both people. Live presence
-- and last seen both follow this function. Its grants stay as they were.
create or replace function private.can_see_presence(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select private.audience_includes_me(s.last_seen_visibility, target)
    from public.user_settings s where s.user_id = target
  ), false);
$$;

create or replace function public.get_public_profiles(user_ids uuid[])
returns table (
  id uuid, display_name text, username text, avatar_path text, bio text
)
language sql stable security definer set search_path = '' as $$
  select p.id, p.display_name, p.username,
         case when private.can_see_photo(p.id) then p.avatar_path end,
         p.bio
  from public.profiles p
  where auth.uid() is not null
    and p.id = any (user_ids[1:100])
    and p.username is not null
    and not exists (
      select 1 from public.blocked_users b
      where b.blocker_id = p.id and b.blocked_user_id = auth.uid()
    );
$$;
