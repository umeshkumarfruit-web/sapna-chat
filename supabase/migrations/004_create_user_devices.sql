-- Ready for push notifications. A later phase adds the push token column.
create table public.user_devices (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  device_name text not null,
  platform    text not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint user_devices_name_length check (char_length(device_name) between 1 and 80),
  constraint user_devices_platform_valid
    check (platform in ('android', 'ios', 'web', 'macos', 'windows', 'linux'))
);

create index user_devices_user_id_idx on public.user_devices (user_id);
