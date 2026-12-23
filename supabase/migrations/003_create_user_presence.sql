-- Last known presence. Live online state comes from Realtime Presence, because
-- a row cannot notice that a phone lost its connection.
create table public.user_presence (
  user_id      uuid primary key references public.profiles (id) on delete cascade,
  is_online    boolean not null default false,
  last_seen_at timestamptz,
  updated_at   timestamptz not null default now()
);

comment on column public.user_presence.is_online is
  'Last reported state. Can be stale after a crash: never show it as live.';
