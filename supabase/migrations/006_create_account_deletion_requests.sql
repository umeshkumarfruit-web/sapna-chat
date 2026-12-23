create table public.account_deletion_requests (
  id           uuid primary key default gen_random_uuid(),
  -- Becomes null when the profile is gone, so the completed request remains.
  user_id      uuid default auth.uid() references public.profiles (id) on delete set null,
  status       text not null default 'pending',
  requested_at timestamptz not null default now(),
  completed_at timestamptz,

  constraint account_deletion_status_valid
    check (status in ('pending', 'processing', 'completed', 'cancelled')),
  constraint account_deletion_completed_at_matches
    check ((status = 'completed') = (completed_at is not null))
);

-- One open request per person.
create unique index account_deletion_one_open_key
  on public.account_deletion_requests (user_id)
  where status in ('pending', 'processing');

create index account_deletion_user_id_idx
  on public.account_deletion_requests (user_id);
