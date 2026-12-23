create table public.blocked_users (
  id              uuid primary key default gen_random_uuid(),
  blocker_id      uuid not null references public.profiles (id) on delete cascade,
  blocked_user_id uuid not null references public.profiles (id) on delete cascade,
  created_at      timestamptz not null default now(),

  constraint blocked_users_not_self check (blocker_id <> blocked_user_id),
  constraint blocked_users_pair_key unique (blocker_id, blocked_user_id)
);

create index blocked_users_blocked_idx on public.blocked_users (blocked_user_id);

alter table public.blocked_users enable row level security;
revoke all on public.blocked_users from anon, authenticated;
grant select on public.blocked_users to authenticated;
grant select, insert, update, delete on public.blocked_users to service_role;

-- Only the blocker. A blocked person must not find out from here.
create policy "Read own blocks" on public.blocked_users
  for select to authenticated using (blocker_id = (select auth.uid()));
