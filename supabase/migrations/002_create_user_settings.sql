create table public.user_settings (
  id                       uuid primary key default gen_random_uuid(),
  user_id                  uuid not null unique references public.profiles (id) on delete cascade,
  theme                    text not null default 'light',
  notification_enabled     boolean not null default true,
  last_seen_visibility     text not null default 'contacts',
  profile_photo_visibility text not null default 'everyone',
  read_receipts_enabled    boolean not null default true,
  created_at               timestamptz not null default now(),
  updated_at               timestamptz not null default now(),

  constraint user_settings_theme_valid
    check (theme in ('light', 'dark', 'system')),
  constraint user_settings_last_seen_valid
    check (last_seen_visibility in ('everyone', 'contacts', 'nobody')),
  constraint user_settings_photo_valid
    check (profile_photo_visibility in ('everyone', 'contacts', 'nobody'))
);
