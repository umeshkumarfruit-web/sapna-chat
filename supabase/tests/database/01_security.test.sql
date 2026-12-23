-- Run with: supabase test db
-- Two accounts, Asha and Bilal. Bilal tries to reach everything of Asha's.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(68);

insert into auth.users (id, phone) values
  ('aaaaaaaa-0000-4000-8000-000000000001', '915550100001'),
  ('bbbbbbbb-0000-4000-8000-000000000002', '915550100002');

create function pg_temp.act_as(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', who, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;
create function pg_temp.act_as_owner() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '', true);
  perform set_config('role', 'none', true);
end $$;
grant execute on all functions in schema pg_temp to public;

-- Sign-up trigger
select is((select count(*)::int from profiles where id::text ~ '^(aaaa|bbbb)'), 2, 'sign-up creates a profile');
select is((select count(*)::int from user_settings where user_id::text ~ '^(aaaa|bbbb)'), 2, 'sign-up creates settings');
select is((select count(*)::int from user_presence where user_id::text ~ '^(aaaa|bbbb)'), 2, 'sign-up creates presence');

-- Structure
select is((select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity), 0, 'every public table has RLS on');
select hasnt_column('public', 'profiles', 'phone', 'profiles hold no phone number');

-- Asha sets up
select pg_temp.act_as('aaaaaaaa-0000-4000-8000-000000000001');
select is(check_username_availability('Asha_01'), 'available', 'free name');
select is(check_username_availability('ab'), 'invalid', 'too short');
select is(check_username_availability(repeat('a', 31)), 'invalid', 'too long');
select is(check_username_availability(repeat('a', 30)), 'available', '30 characters fit');
select is(check_username_availability('asha.iyer'), 'invalid', 'dots are refused');
select is(check_username_availability('आशा_01'), 'invalid', 'only English letters');
select is(check_username_availability('AdMiN'), 'reserved', 'reserved in any case');
select lives_ok($$ select complete_profile('  Asha Iyer ', 'Asha_01', 'Hello', 'aaaaaaaa-0000-4000-8000-000000000001/one.jpg') $$, 'setup works');
select is((select display_name from profiles), 'Asha Iyer', 'the name is trimmed');

-- Bilal and the username rules
select pg_temp.act_as('bbbbbbbb-0000-4000-8000-000000000002');
select is(check_username_availability('ASHA_01'), 'taken', 'case does not matter');
select throws_ok($$ select complete_profile('Bilal', 'aSHA_01', '', null) $$, 'P0001', 'username_taken', 'a taken name is refused');
select throws_ok($$ select complete_profile('Bilal', 'support', '', null) $$, 'P0001', 'username_reserved', 'a reserved name is refused');
select throws_ok($$ select complete_profile('Bilal', 'a b', '', null) $$, 'P0001', 'username_invalid', 'an invalid name is refused');
select throws_ok($$ select complete_profile('B', 'bilal', '', null) $$, 'P0001', 'display_name_invalid', 'a short display name is refused');
select throws_ok($$ select complete_profile('Bilal', 'bilal', repeat('x', 121), null) $$, '23514', null, 'a long bio is refused');
select throws_ok($$ select complete_profile('Bilal', 'bilal', '', 'aaaaaaaa-0000-4000-8000-000000000001/one.jpg') $$, '23514', null, 'cannot use the picture path of someone else');
select is((select username from profiles), null, 'a failed setup saves nothing');
select lives_ok($$ select complete_profile('Bilal Khan', 'bilal', '', null) $$, 'Bilal sets up');

-- Bilal against Asha's rows
select is((select count(*)::int from profiles), 1, 'sees only his own profile row');
select is((select count(*)::int from user_settings), 1, 'sees only his own settings');
select is((select count(*)::int from user_presence), 1, 'sees only his own presence');
select is_empty($$ update profiles set display_name = 'Hacked' where id = 'aaaaaaaa-0000-4000-8000-000000000001' returning 1 $$, 'cannot edit her profile');
select is_empty($$ update user_settings set theme = 'dark' where user_id = 'aaaaaaaa-0000-4000-8000-000000000001' returning 1 $$, 'cannot edit her settings');
select throws_ok($$ update user_presence set is_online = true $$, '42501', null, 'cannot write presence directly');
select throws_ok($$ update profiles set username = 'sneaky' $$, '42501', null, 'cannot skip the username function');
select throws_ok($$ update profiles set id = 'aaaaaaaa-0000-4000-8000-000000000001' $$, '42501', null, 'cannot change a profile id');
select throws_ok($$ insert into profiles (id) values (gen_random_uuid()) $$, '42501', null, 'cannot create profiles');
select throws_ok($$ delete from profiles $$, '42501', null, 'cannot delete profiles');
select throws_ok($$ update user_settings set user_id = 'aaaaaaaa-0000-4000-8000-000000000001' $$, '42501', null, 'cannot move settings');
select throws_ok($$ update user_settings set theme = 'neon' $$, '23514', null, 'unknown theme is refused');
select throws_ok($$ insert into username_history (user_id, old_username, new_username) values ('aaaaaaaa-0000-4000-8000-000000000001', 'a', 'b') $$, '42501', null, 'cannot write history');
select throws_ok($$ select * from private.reserved_usernames $$, '42501', null, 'cannot read internal tables');
select throws_ok($$ select phone from auth.users $$, '42501', null, 'cannot read phone numbers');

-- Public profiles
select is((select username from get_public_profiles(array['aaaaaaaa-0000-4000-8000-000000000001']::uuid[])), 'Asha_01', 'can read her public card');
select isnt((select avatar_path from get_public_profiles(array['aaaaaaaa-0000-4000-8000-000000000001']::uuid[])), null, 'photo is visible to everyone by default');
select pg_temp.act_as('aaaaaaaa-0000-4000-8000-000000000001');
select lives_ok($$ update user_settings set profile_photo_visibility = 'nobody' $$, 'Asha hides her photo');
select pg_temp.act_as('bbbbbbbb-0000-4000-8000-000000000002');
select is((select avatar_path from get_public_profiles(array['aaaaaaaa-0000-4000-8000-000000000001']::uuid[])), null, 'a hidden photo is not returned');

-- Username change and history
select lives_ok($$ select change_username('Bilal_K') $$, 'changes his username');
select throws_ok($$ select change_username('asha_01') $$, 'P0001', 'username_taken', 'cannot change to a taken name');
select results_eq($$ select old_username, new_username from username_history $$, $$ values ('bilal', 'Bilal_K') $$, 'one change is recorded');
select pg_temp.act_as('aaaaaaaa-0000-4000-8000-000000000001');
select is((select count(*)::int from username_history), 0, 'Asha cannot see his history');

-- Presence
select lives_ok($$ select touch_presence(true) $$, 'Asha comes online');
select ok((select is_online and last_seen_at is not null from user_presence), 'her presence is stored');
select is((select count(*)::int from get_last_seen(array['aaaaaaaa-0000-4000-8000-000000000001']::uuid[])), 1, 'she can read her own last seen');
select pg_temp.act_as('bbbbbbbb-0000-4000-8000-000000000002');
select is((select count(*)::int from get_last_seen(array['aaaaaaaa-0000-4000-8000-000000000001']::uuid[])), 0, 'last seen for contacts only is hidden');
select set_config('realtime.topic', 'presence:aaaaaaaa-0000-4000-8000-000000000001', true);
select throws_ok($$ insert into realtime.messages (topic, extension) values ('x', 'presence') $$, '42501', null, 'cannot announce as Asha');
select ok(not private.can_see_presence('aaaaaaaa-0000-4000-8000-000000000001'), 'cannot listen to hidden presence');
select set_config('realtime.topic', 'presence:bbbbbbbb-0000-4000-8000-000000000002', true);
select lives_ok($$ insert into realtime.messages (topic, extension) values ('x', 'presence') $$, 'can announce himself');
select set_config('realtime.topic', 'room:1', true);
select throws_ok($$ insert into realtime.messages (topic, extension) values ('x', 'presence') $$, '42501', null, 'other topics are closed');

-- Devices
select lives_ok($$ insert into user_devices (device_name, platform) values ('Pixel', 'android') $$, 'registers his own device');
select throws_ok($$ insert into user_devices (user_id, device_name, platform) values ('aaaaaaaa-0000-4000-8000-000000000001', 'Spy', 'web') $$, '42501', null, 'cannot register a device for her');
select throws_ok($$ insert into user_devices (device_name, platform) values ('Fridge', 'fridge') $$, '23514', null, 'unknown platform is refused');
select pg_temp.act_as('aaaaaaaa-0000-4000-8000-000000000001');
select is_empty($$ delete from user_devices returning 1 $$, 'Asha cannot remove his device');

-- Deletion requests
select throws_ok($$ insert into account_deletion_requests (user_id) values ('bbbbbbbb-0000-4000-8000-000000000002') $$, '42501', null, 'cannot request deletion for him');
select throws_ok($$ insert into account_deletion_requests (status) values ('completed') $$, '42501', null, 'cannot choose the status');
select lives_ok($$ insert into account_deletion_requests default values $$, 'can request her own deletion');
select throws_ok($$ insert into account_deletion_requests default values $$, '23505', null, 'only one open request');
select throws_ok($$ update account_deletion_requests set status = 'completed' $$, '42501', null, 'cannot complete it herself');
select lives_ok($$ select cancel_account_deletion() $$, 'can cancel it');
select lives_ok($$ insert into account_deletion_requests default values $$, 'can ask again after cancelling');

-- Signed-out visitors
select set_config('request.jwt.claims', '{"role":"anon"}', true), set_config('role', 'anon', true);
select throws_ok($$ select * from profiles $$, '42501', null, 'anon cannot read profiles');
select throws_ok($$ select check_username_availability('someone') $$, '42501', null, 'anon cannot probe usernames');
select throws_ok($$ select * from get_public_profiles(array[]::uuid[]) $$, '42501', null, 'anon cannot read public cards');

select pg_temp.act_as_owner();
select * from finish();
rollback;
