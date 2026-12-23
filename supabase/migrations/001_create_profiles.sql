-- Public identity of a person. Phone numbers stay in auth.users and are never
-- copied here.

-- Helpers and internal data that the Data API must never expose.
create schema if not exists private;
revoke all on schema private from public;

create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  username     text,
  avatar_path  text,
  bio          text not null default '',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),

  constraint profiles_display_name_valid check (
    display_name is null
    or (display_name = btrim(display_name) and char_length(display_name) between 2 and 40)
  ),
  constraint profiles_username_valid check (
    username is null or username ~ '^[A-Za-z0-9_]{3,30}$'
  ),
  constraint profiles_bio_length check (char_length(bio) <= 120),
  -- A profile can only point at a file inside its owner's own folder.
  constraint profiles_avatar_path_own check (
    avatar_path is null
    or avatar_path ~ ('^' || id::text || '/[A-Za-z0-9_-]+\.(jpg|png|webp)$')
  )
);

-- This index is what stops two people from taking the same name at the same
-- moment. Every earlier check is only for a friendlier message.
create unique index profiles_username_lower_key on public.profiles (lower(username));

comment on table public.profiles is
  'Public identity. Username and display name are null until setup is finished.';

-- Names nobody can register, compared in lower case.
create table private.reserved_usernames (
  username text primary key check (username = lower(username))
);

insert into private.reserved_usernames (username) values
  ('admin'), ('administrator'), ('root'), ('system'), ('support'), ('help'),
  ('helpdesk'), ('security'), ('moderator'), ('mod'), ('staff'), ('team'),
  ('official'), ('verified'), ('sapna'), ('sapnachat'), ('sapna_chat'),
  ('supabase'), ('postgres'), ('null'), ('undefined'), ('anonymous'),
  ('everyone'), ('here'), ('me'), ('you'), ('user'), ('username'),
  ('deleted'), ('deleted_user'), ('api'), ('www'), ('mail'), ('info'),
  ('contact'), ('about'), ('login'), ('signup'), ('settings'), ('profile');
