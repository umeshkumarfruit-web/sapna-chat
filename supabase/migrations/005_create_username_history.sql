-- Written only by a trigger on profiles.
create table public.username_history (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  old_username text not null,
  new_username text not null,
  changed_at   timestamptz not null default now()
);

create index username_history_user_id_idx
  on public.username_history (user_id, changed_at desc);
