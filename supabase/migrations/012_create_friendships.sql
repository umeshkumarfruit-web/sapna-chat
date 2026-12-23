-- One row per pair. The smaller id always comes first, so a pair cannot be
-- stored twice the other way round.
create table public.friendships (
  id          uuid primary key default gen_random_uuid(),
  user_one_id uuid not null references public.profiles (id) on delete cascade,
  user_two_id uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now(),

  constraint friendships_ordered check (user_one_id < user_two_id),
  constraint friendships_pair_key unique (user_one_id, user_two_id)
);

create index friendships_user_two_idx on public.friendships (user_two_id);

alter table public.friendships enable row level security;
revoke all on public.friendships from anon, authenticated;
grant select on public.friendships to authenticated;
grant select, insert, update, delete on public.friendships to service_role;

create policy "Read own friendships" on public.friendships
  for select to authenticated
  using ((select auth.uid()) in (user_one_id, user_two_id));
