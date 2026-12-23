-- SECURITY DEFINER functions use an empty search_path and full names, so nobody
-- can redirect them to other objects. Each takes the caller from auth.uid().
-- Errors carry a short code as their message, which the app translates.

-- Timestamps ---------------------------------------------------------------
create function private.set_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger profiles_set_updated_at before update on public.profiles
  for each row execute function private.set_updated_at();
create trigger user_settings_set_updated_at before update on public.user_settings
  for each row execute function private.set_updated_at();
create trigger user_devices_set_updated_at before update on public.user_devices
  for each row execute function private.set_updated_at();

-- Username rules -----------------------------------------------------------
create function private.guard_username() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.username is not null and exists (
    select 1 from private.reserved_usernames r where r.username = lower(new.username)
  ) then
    raise exception using errcode = 'P0001', message = 'username_reserved';
  end if;
  if tg_op = 'UPDATE' and old.username is not null and new.username is null then
    raise exception using errcode = 'P0001', message = 'username_required';
  end if;
  return new;
end;
$$;

create trigger profiles_guard_username
  before insert or update of username on public.profiles
  for each row execute function private.guard_username();

create function private.log_username_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.username_history (user_id, old_username, new_username)
  values (new.id, old.username, new.username);
  return null;
end;
$$;

create trigger profiles_log_username_change
  after update of username on public.profiles
  for each row
  when (old.username is not null and old.username is distinct from new.username)
  execute function private.log_username_change();

-- New accounts ------------------------------------------------------------
create function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  insert into public.user_settings (user_id) values (new.id) on conflict do nothing;
  insert into public.user_presence (user_id) values (new.id) on conflict do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- Accounts that existed before this migration.
insert into public.profiles (id) select id from auth.users on conflict do nothing;
insert into public.user_settings (user_id) select id from public.profiles on conflict do nothing;
insert into public.user_presence (user_id) select id from public.profiles on conflict do nothing;

-- Usernames, called by the app ---------------------------------------------
-- Answers: available, taken, reserved, invalid. Never says who owns a name.
create function public.check_username_availability(candidate text) returns text
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'not_authenticated';
  end if;
  if candidate is null or candidate !~ '^[A-Za-z0-9_]{3,30}$' then
    return 'invalid';
  end if;
  if exists (
    select 1 from private.reserved_usernames r where r.username = lower(candidate)
  ) then
    return 'reserved';
  end if;
  if exists (
    select 1 from public.profiles p
    where lower(p.username) = lower(candidate) and p.id <> auth.uid()
  ) then
    return 'taken';
  end if;
  return 'available';
end;
$$;

-- Finishes setup in one step: all of it is saved, or none of it.
create function public.complete_profile(
  p_display_name text,
  p_username     text,
  p_bio          text,
  p_avatar_path  text
) returns public.profiles
language plpgsql security definer set search_path = '' as $$
declare
  saved public.profiles;
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'not_authenticated';
  end if;
  if p_username is null or p_username !~ '^[A-Za-z0-9_]{3,30}$' then
    raise exception using errcode = 'P0001', message = 'username_invalid';
  end if;
  if p_display_name is null
    or char_length(btrim(p_display_name)) not between 2 and 40 then
    raise exception using errcode = 'P0001', message = 'display_name_invalid';
  end if;

  update public.profiles
  set display_name = btrim(p_display_name),
      username     = p_username,
      bio          = btrim(coalesce(p_bio, '')),
      avatar_path  = p_avatar_path
  where id = auth.uid()
  returning * into saved;

  if saved.id is null then
    raise exception using errcode = 'P0001', message = 'profile_missing';
  end if;
  return saved;
exception
  when unique_violation then
    raise exception using errcode = 'P0001', message = 'username_taken';
end;
$$;

create function public.change_username(new_username text) returns public.profiles
language plpgsql security definer set search_path = '' as $$
declare
  saved public.profiles;
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'not_authenticated';
  end if;
  if new_username is null or new_username !~ '^[A-Za-z0-9_]{3,30}$' then
    raise exception using errcode = 'P0001', message = 'username_invalid';
  end if;

  update public.profiles set username = new_username
  where id = auth.uid()
  returning * into saved;

  if saved.id is null then
    raise exception using errcode = 'P0001', message = 'profile_missing';
  end if;
  return saved;
exception
  when unique_violation then
    raise exception using errcode = 'P0001', message = 'username_taken';
end;
$$;

-- Reading other people ------------------------------------------------------
-- The only way to read another profile. It honours the photo setting. Until
-- friends exist, 'contacts' is treated like 'nobody'.
create function public.get_public_profiles(user_ids uuid[])
returns table (
  id uuid, display_name text, username text, avatar_path text, bio text
)
language sql stable security definer set search_path = '' as $$
  select p.id, p.display_name, p.username,
         case when p.id = auth.uid() or s.profile_photo_visibility = 'everyone'
              then p.avatar_path end,
         p.bio
  from public.profiles p
  join public.user_settings s on s.user_id = p.id
  where auth.uid() is not null
    and p.id = any (user_ids[1:100])
    and p.username is not null;
$$;

-- Presence -------------------------------------------------------------------
create function private.can_see_presence(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (
    target = auth.uid()
    or exists (
      select 1 from public.user_settings s
      where s.user_id = target and s.last_seen_visibility = 'everyone'
    )
  );
$$;

-- The server sets the time, so nobody can claim a false one. Repeated calls
-- within a minute are dropped unless the state changed.
create function public.touch_presence(online boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'not_authenticated';
  end if;
  update public.user_presence
  set is_online = coalesce(online, false), last_seen_at = now(), updated_at = now()
  where user_id = auth.uid()
    and (is_online is distinct from coalesce(online, false)
         or updated_at < now() - interval '1 minute'
         or last_seen_at is null);
end;
$$;

create function public.get_last_seen(user_ids uuid[])
returns table (user_id uuid, last_seen_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select p.user_id, p.last_seen_at
  from public.user_presence p
  where p.user_id = any (user_ids[1:100])
    and private.can_see_presence(p.user_id);
$$;

-- Account deletion -----------------------------------------------------------
create function public.cancel_account_deletion() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'not_authenticated';
  end if;
  update public.account_deletion_requests set status = 'cancelled'
  where user_id = auth.uid() and status = 'pending';
end;
$$;
