-- Two layers. Grants say which columns a role may touch at all. Policies say
-- which rows. Signed-out visitors (anon) get nothing.

alter table public.profiles                  enable row level security;
alter table public.user_settings             enable row level security;
alter table public.user_presence             enable row level security;
alter table public.user_devices              enable row level security;
alter table public.username_history          enable row level security;
alter table public.account_deletion_requests enable row level security;
alter table private.reserved_usernames       enable row level security;

revoke all on
  public.profiles, public.user_settings, public.user_presence,
  public.user_devices, public.username_history, public.account_deletion_requests
from anon, authenticated;

-- profiles: usernames change only through the functions, so they have no grant.
grant select on public.profiles to authenticated;
grant update (display_name, bio, avatar_path) on public.profiles to authenticated;

create policy "Read own profile" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy "Update own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- user_settings
grant select on public.user_settings to authenticated;
grant update (theme, notification_enabled, last_seen_visibility,
              profile_photo_visibility, read_receipts_enabled)
  on public.user_settings to authenticated;

create policy "Read own settings" on public.user_settings
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Update own settings" on public.user_settings
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- user_presence: written only by touch_presence().
grant select on public.user_presence to authenticated;

create policy "Read own presence" on public.user_presence
  for select to authenticated using (user_id = (select auth.uid()));

-- user_devices
grant select, delete on public.user_devices to authenticated;
grant insert (user_id, device_name, platform) on public.user_devices to authenticated;
grant update (device_name) on public.user_devices to authenticated;

create policy "Read own devices" on public.user_devices
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Add own devices" on public.user_devices
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Rename own devices" on public.user_devices
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Remove own devices" on public.user_devices
  for delete to authenticated using (user_id = (select auth.uid()));

-- username_history: written only by a trigger.
grant select on public.username_history to authenticated;

create policy "Read own username history" on public.username_history
  for select to authenticated using (user_id = (select auth.uid()));

-- account_deletion_requests: status and dates cannot be chosen by the app.
grant select on public.account_deletion_requests to authenticated;
grant insert (user_id) on public.account_deletion_requests to authenticated;

create policy "Read own deletion requests" on public.account_deletion_requests
  for select to authenticated using (user_id = (select auth.uid()));
create policy "Request own deletion" on public.account_deletion_requests
  for insert to authenticated with check (user_id = (select auth.uid()));

-- Functions. Postgres lets everyone run new functions, so take that back first.
revoke execute on function
  public.check_username_availability(text),
  public.complete_profile(text, text, text, text),
  public.change_username(text),
  public.get_public_profiles(uuid[]),
  public.touch_presence(boolean),
  public.get_last_seen(uuid[]),
  public.cancel_account_deletion()
from public, anon;
revoke execute on all functions in schema private from public, anon, authenticated;

grant execute on function
  public.check_username_availability(text),
  public.complete_profile(text, text, text, text),
  public.change_username(text),
  public.get_public_profiles(uuid[]),
  public.touch_presence(boolean),
  public.get_last_seen(uuid[]),
  public.cancel_account_deletion()
to authenticated;

-- Server-side jobs (never the app) use service_role.
grant select, insert, update, delete on
  public.profiles, public.user_settings, public.user_presence,
  public.user_devices, public.username_history, public.account_deletion_requests
to service_role;
