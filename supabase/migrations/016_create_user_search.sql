-- Finds text in the middle of a name without reading every profile.
create extension if not exists pg_trgm with schema extensions;
create index profiles_username_search_idx on public.profiles
  using gin (lower(username) extensions.gin_trgm_ops);
create index profiles_display_name_search_idx on public.profiles
  using gin (lower(display_name) extensions.gin_trgm_ops);

-- Best matches first: 0 exact username or phone, 1 username starts with it,
-- 2 display name starts with it, 3 found anywhere. For the next page, pass the
-- match_rank and username of the last row.
--
-- p_phone needs the whole number with its country code, and finds only people
-- who turned phone_discoverable on. The number itself is never returned.
create function public.search_users(
  p_query          text,
  p_phone          text default null,
  p_limit          int  default 20,
  p_after_rank     int  default null,
  p_after_username text default null
) returns table (
  id uuid, display_name text, username text, avatar_path text, bio text,
  relationship text, request_id uuid, can_see_presence boolean, match_rank int
)
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
declare
  me uuid := private.require_user();
  needle text := lower(left(ltrim(btrim(coalesce(p_query, '')), '@'), 50));
  -- Wildcards are searched for as plain characters. "_" is common in usernames.
  pattern text := replace(replace(replace(needle, '\', '\\'), '%', '\%'), '_', '\_');
  digits text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
  by_phone uuid;
begin
  if char_length(digits) between 8 and 15 then
    select u.id into by_phone
    from auth.users u
    join public.user_settings s on s.user_id = u.id
    where u.phone = digits and s.phone_discoverable;
  end if;
  if char_length(needle) < 2 and by_phone is null then
    return;
  end if;

  return query
  with matches as (
    select p.id as user_id, lower(p.username) as name_key,
           case when p.id = by_phone or lower(p.username) = needle then 0
                when lower(p.username) like pattern || '%' then 1
                when lower(p.display_name) like pattern || '%' then 2
                else 3 end as rank
    from public.profiles p
    where p.username is not null
      and p.id <> me
      and (p.id = by_phone
           or (char_length(needle) >= 2
               and (lower(p.username) like '%' || pattern || '%'
                    or lower(p.display_name) like '%' || pattern || '%')))
      and not private.is_blocked_between(me, p.id)
  ), page as (
    select m.* from matches m
    where p_after_rank is null
       or (m.rank, m.name_key) > (p_after_rank, lower(coalesce(p_after_username, '')))
    order by m.rank, m.name_key
    limit least(greatest(coalesce(p_limit, 20), 1), 50)
  )
  select c.id, c.display_name, c.username, c.avatar_path, c.bio,
         c.relationship, c.request_id, c.can_see_presence, page.rank
  from page
  join private.user_cards(array(select user_id from page)) c on c.id = page.user_id
  order by page.rank, page.name_key;
end;
$$;

revoke execute on function public.search_users(text, text, int, int, text)
  from public, anon;
grant execute on function public.search_users(text, text, int, int, text)
  to authenticated;
