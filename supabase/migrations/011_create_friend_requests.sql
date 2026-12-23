-- One row per request. Finished requests stay as a record.
-- The app never writes here directly: see 015.
create table public.friend_requests (
  id          uuid primary key default gen_random_uuid(),
  sender_id   uuid not null references public.profiles (id) on delete cascade,
  receiver_id uuid not null references public.profiles (id) on delete cascade,
  status      text not null default 'pending',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint friend_requests_not_self check (sender_id <> receiver_id),
  constraint friend_requests_status_valid
    check (status in ('pending', 'accepted', 'rejected', 'cancelled'))
);

-- One open request per pair, whichever of the two sent it.
create unique index friend_requests_one_pending_key on public.friend_requests
  (least(sender_id, receiver_id), greatest(sender_id, receiver_id))
  where status = 'pending';
create index friend_requests_sender_idx
  on public.friend_requests (sender_id, created_at desc);
create index friend_requests_receiver_idx
  on public.friend_requests (receiver_id, created_at desc);

create trigger friend_requests_set_updated_at before update on public.friend_requests
  for each row execute function private.set_updated_at();

alter table public.friend_requests enable row level security;
revoke all on public.friend_requests from anon, authenticated;
grant select on public.friend_requests to authenticated;
grant select, insert, update, delete on public.friend_requests to service_role;

create policy "Read sent and received requests" on public.friend_requests
  for select to authenticated
  using ((select auth.uid()) in (sender_id, receiver_id));
