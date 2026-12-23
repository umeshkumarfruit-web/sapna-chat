-- Run with: supabase test db
-- Asha, Bilal and Chitra: search, requests, friends, blocks and their limits.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(99);

insert into auth.users (id, phone) values
  ('aaaaaaaa-0000-4000-8000-000000000001', '915550100001'),
  ('bbbbbbbb-0000-4000-8000-000000000002', '915550100002'),
  ('cccccccc-0000-4000-8000-000000000003', '915550100003'),
  ('dddddddd-0000-4000-8000-000000000004', '915550100004');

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
create function pg_temp.asha() returns uuid language sql immutable as $$ select 'aaaaaaaa-0000-4000-8000-000000000001'::uuid $$;
create function pg_temp.bilal() returns uuid language sql immutable as $$ select 'bbbbbbbb-0000-4000-8000-000000000002'::uuid $$;
create function pg_temp.chitra() returns uuid language sql immutable as $$ select 'cccccccc-0000-4000-8000-000000000003'::uuid $$;
-- How the current person sees someone, and the open request between them.
create function pg_temp.sees(who uuid) returns text language sql as $$ select relationship from public.get_user_profile(who) $$;
create function pg_temp.request(who uuid) returns uuid language sql as $$ select request_id from public.get_user_profile(who) $$;
grant execute on all functions in schema pg_temp to public;

-- The fourth account never finishes setup.
select pg_temp.act_as(pg_temp.asha()::text);
select lives_ok($$ select complete_profile('Asha Tester', 'zz_asha_01', 'Hello', pg_temp.asha() || '/one.jpg') $$, 'Asha sets up');
select pg_temp.act_as(pg_temp.bilal()::text);
select lives_ok($$ select complete_profile('Bilal Tester', 'zz_bilal', '', null) $$, 'Bilal sets up');
select pg_temp.act_as(pg_temp.chitra()::text);
select lives_ok($$ select complete_profile('Chitra Zzasha', 'zzxasha', '', null) $$, 'Chitra sets up');

-- Search (Bilal looks for others)
select pg_temp.act_as(pg_temp.bilal()::text);
select results_eq($$ select username from search_users('ZZ_ASHA_01') $$, $$ values ('zz_asha_01') $$, 'exact username, any case');
select results_eq($$ select username from search_users('@zz_ash') $$, $$ values ('zz_asha_01') $$, 'partial username; "_" is not a wildcard');
select results_eq($$ select username from search_users('asha test') $$, $$ values ('zz_asha_01') $$, 'display name');
select results_eq($$ select username, match_rank from search_users('zzasha') $$, $$ values ('zzxasha', 3) $$, 'middle of a display name');
select is_empty($$ select 1 from search_users('zz_bilal') $$, 'never finds yourself');
select is_empty($$ select 1 from search_users('z') $$, 'one letter is not enough');
select is_empty($$ select 1 from search_users('%%') $$, '"%" is not a wildcard');
select is_empty($$ select 1 from search_users('dddddddd') $$, 'unfinished accounts are hidden');
select is((select count(*)::int from search_users('zz', null, 1)), 1, 'the page size is respected');
select results_eq(
  $$ select n.username from search_users('zz', null, 1) f, search_users('zz', null, 1, f.match_rank, f.username) n $$,
  $$ values ('zzxasha') $$, 'the next page continues after the last row');
select is((select count(*)::int from search_users('zz', null, 1000)), 2, 'a huge page size is cut, not refused');

-- Phone numbers
select is_empty($$ select 1 from search_users('', '+91 55501 00001') $$, 'phone search is off by default');
select is_empty($$ select 1 from search_users('915550100001') $$, 'a number typed as text finds nothing');
select pg_temp.act_as(pg_temp.asha()::text);
select lives_ok($$ update user_settings set phone_discoverable = true $$, 'Asha allows phone search');
select pg_temp.act_as(pg_temp.bilal()::text);
select results_eq($$ select username from search_users('', '+91 55501 00001') $$, $$ values ('zz_asha_01') $$, 'then the whole number finds her');
select is_empty($$ select 1 from search_users('', '5550100001') $$, 'a part of the number does not');
select unalike((select row_to_json(s)::text from search_users('', '915550100001') s), '%5550100001%', 'and the number is never returned');
select throws_ok($$ select private.user_cards(array[pg_temp.asha()]) $$, '42501', null, 'internal functions are closed');

-- Sending
select throws_ok($$ select send_friend_request(pg_temp.bilal()) $$, 'P0001', 'user_unavailable', 'not to yourself');
select throws_ok($$ select send_friend_request('eeeeeeee-0000-4000-8000-000000000009') $$, 'P0001', 'user_unavailable', 'not to nobody');
select throws_ok($$ select send_friend_request('dddddddd-0000-4000-8000-000000000004') $$, 'P0001', 'user_unavailable', 'not to an unfinished account');
select lives_ok($$ select send_friend_request(pg_temp.asha()) $$, 'Bilal asks Asha');
select throws_ok($$ select send_friend_request(pg_temp.asha()) $$, 'P0001', 'request_pending', 'not twice');
select is(pg_temp.sees(pg_temp.asha()), 'request_sent', 'he sees it as sent');
select throws_ok($$ insert into friend_requests (sender_id, receiver_id) values (pg_temp.asha(), pg_temp.bilal()) $$, '42501', null, 'cannot write a request in her name');
select throws_ok($$ update friend_requests set status = 'accepted' $$, '42501', null, 'cannot accept through the table');
select throws_ok($$ select accept_friend_request(pg_temp.request(pg_temp.asha())) $$, 'P0001', 'request_unavailable', 'the sender cannot accept');
select throws_ok($$ select reject_friend_request(pg_temp.request(pg_temp.asha())) $$, 'P0001', 'request_unavailable', 'the sender cannot reject');

-- Chitra is nobody here
select pg_temp.act_as_owner();
select set_config('test.request', (select id::text from friend_requests where sender_id = pg_temp.bilal()), true);
select pg_temp.act_as(pg_temp.chitra()::text);
select is_empty($$ select 1 from friend_requests $$, 'others cannot see the request');
select throws_ok($$ select accept_friend_request(current_setting('test.request')::uuid) $$, 'P0001', 'request_unavailable', 'others cannot accept it');
select throws_ok($$ select cancel_friend_request(current_setting('test.request')::uuid) $$, 'P0001', 'request_unavailable', 'others cannot cancel it');

-- Asha answers
select pg_temp.act_as(pg_temp.asha()::text);
select is((select count(*)::int from friend_requests), 1, 'the receiver sees the request');
select is(pg_temp.sees(pg_temp.bilal()), 'request_received', 'as received');
select throws_ok($$ select send_friend_request(pg_temp.bilal()) $$, 'P0001', 'request_received', 'no second request the other way');
select throws_ok($$ select cancel_friend_request(pg_temp.request(pg_temp.bilal())) $$, 'P0001', 'request_unavailable', 'the receiver cannot cancel');
select lives_ok($$ select reject_friend_request(pg_temp.request(pg_temp.bilal())) $$, 'she rejects');
select is_empty($$ select 1 from friendships $$, 'rejecting makes no friendship');
select is(pg_temp.sees(pg_temp.bilal()), 'none', 'they are strangers again');
select throws_ok($$ select accept_friend_request(current_setting('test.request')::uuid) $$, 'P0001', 'request_unavailable', 'a rejected request stays closed');

-- Cancel, then ask again and accept
select pg_temp.act_as(pg_temp.bilal()::text);
select lives_ok($$ select send_friend_request(pg_temp.asha()) $$, 'Bilal asks again');
select lives_ok($$ select cancel_friend_request(pg_temp.request(pg_temp.asha())) $$, 'and cancels');
select is_empty($$ select 1 from get_connections() $$, 'nothing is open');
select lives_ok($$ select send_friend_request(pg_temp.asha()) $$, 'and asks once more');
select pg_temp.act_as(pg_temp.asha()::text);
select is((select count(*)::int from get_last_seen(array[pg_temp.bilal()])), 0, 'last seen for contacts is hidden before');
select set_config('test.request', pg_temp.request(pg_temp.bilal())::text, true);
select lives_ok($$ select accept_friend_request(pg_temp.request(pg_temp.bilal())) $$, 'Asha accepts');
select throws_ok($$ select accept_friend_request(current_setting('test.request')::uuid) $$, 'P0001', 'request_unavailable', 'only once');
select is((select count(*)::int from friendships), 1, 'one friendship');
select results_eq($$ select id, relationship from get_connections() $$, $$ values (pg_temp.bilal(), 'friend') $$, 'Bilal is in her contacts');
select is((select status from friend_requests where id = current_setting('test.request')::uuid), 'accepted', 'the request is accepted');
select throws_ok($$ select send_friend_request(pg_temp.bilal()) $$, 'P0001', 'already_friends', 'friends need no request');

-- What friends may see
select ok(private.can_see_presence(pg_temp.bilal()), 'a friend can follow presence for contacts');
select is((select count(*)::int from get_last_seen(array[pg_temp.bilal()])), 1, 'and see last seen');
select lives_ok($$ update user_settings set profile_photo_visibility = 'contacts' $$, 'Asha shows her photo to contacts');
select pg_temp.act_as(pg_temp.bilal()::text);
select results_eq($$ select id, relationship from get_connections() $$, $$ values (pg_temp.asha(), 'friend') $$, 'Asha is in his contacts');
select isnt((select avatar_path from get_user_profile(pg_temp.asha())), null, 'a friend sees the photo');
select pg_temp.act_as(pg_temp.chitra()::text);
select is((select avatar_path from get_user_profile(pg_temp.asha())), null, 'a stranger does not');
select is((select avatar_path from get_public_profiles(array[pg_temp.asha()])), null, 'nor through the older function');
select ok(not private.can_see_presence(pg_temp.asha()), 'a stranger cannot follow presence');
select is_empty($$ select 1 from friendships $$, 'a stranger cannot see the friendship');
select lives_ok($$ select remove_friend(pg_temp.asha()) $$, 'removing a stranger does nothing');
select throws_ok($$ insert into friendships (user_one_id, user_two_id) values (pg_temp.asha(), pg_temp.chitra()) $$, '42501', null, 'cannot write friendships');
select throws_ok($$ delete from friendships $$, '42501', null, 'cannot delete friendships');

-- Rules in the tables themselves, even for the server
select pg_temp.act_as_owner();
select is((select count(*)::int from friendships where user_one_id = pg_temp.asha()), 1, 'the friendship is still there');
select throws_ok($$ insert into friendships (user_one_id, user_two_id) values (pg_temp.bilal(), pg_temp.asha()) $$, '23514', null, 'a pair has one order');
select throws_ok($$ insert into friendships (user_one_id, user_two_id) values (pg_temp.asha(), pg_temp.bilal()) $$, '23505', null, 'a pair is stored once');
select throws_ok($$ insert into friend_requests (sender_id, receiver_id) values (pg_temp.asha(), pg_temp.asha()) $$, '23514', null, 'no request to yourself');
select throws_ok($$ insert into blocked_users (blocker_id, blocked_user_id) values (pg_temp.asha(), pg_temp.asha()) $$, '23514', null, 'no blocking yourself');
select throws_ok($$ insert into friend_requests (sender_id, receiver_id) values (pg_temp.asha(), pg_temp.chitra()), (pg_temp.chitra(), pg_temp.asha()) $$, '23505', null, 'one open request per pair');

-- Blocking: Asha blocks Bilal (friend) and Chitra (open request)
select pg_temp.act_as(pg_temp.chitra()::text);
select lives_ok($$ select send_friend_request(pg_temp.asha()) $$, 'Chitra asks Asha');
select pg_temp.act_as(pg_temp.asha()::text);
select throws_ok($$ select block_user(pg_temp.asha()) $$, 'P0001', 'user_unavailable', 'cannot block yourself');
select lives_ok($$ select block_user(pg_temp.bilal()), block_user(pg_temp.bilal()), block_user(pg_temp.chitra()) $$, 'Asha blocks both, one twice');
select is((select count(*)::int from blocked_users), 2, 'each is blocked once');
select is_empty($$ select 1 from get_connections() $$, 'friendship and open request are gone');
select is_empty($$ select 1 from search_users('zz') $$, 'she does not find them');
select is(pg_temp.sees(pg_temp.bilal()), 'blocked', 'she sees that he is blocked');
select throws_ok($$ select send_friend_request(pg_temp.bilal()) $$, 'P0001', 'user_blocked', 'she must unblock first');
select is((select count(*)::int from get_blocked_users()), 2, 'both are in her list');

select pg_temp.act_as(pg_temp.bilal()::text);
select is_empty($$ select 1 from blocked_users $$, 'he cannot see the block');
select is_empty($$ select 1 from get_blocked_users() $$, 'nor in his own list');
select is_empty($$ select 1 from search_users('zz_asha') $$, 'he does not find her');
select is_empty($$ select 1 from search_users('', '915550100001') $$, 'not by phone either');
select is_empty($$ select 1 from get_user_profile(pg_temp.asha()) $$, 'nor open her profile');
select throws_ok($$ select send_friend_request(pg_temp.asha()) $$, 'P0001', 'user_unavailable', 'nor ask, and the answer does not say why');
select ok(not private.can_see_presence(pg_temp.asha()), 'nor follow her presence');
select lives_ok($$ select unblock_user(pg_temp.asha()) $$, 'he can call unblock');
select throws_ok($$ insert into blocked_users (blocker_id, blocked_user_id) values (pg_temp.asha(), pg_temp.chitra()) $$, '42501', null, 'cannot write blocks');

select pg_temp.act_as(pg_temp.asha()::text);
select is((select count(*)::int from blocked_users), 2, 'but only she can lift her block');
select lives_ok($$ select unblock_user(pg_temp.bilal()) $$, 'she unblocks him');
select is(pg_temp.sees(pg_temp.bilal()), 'none', 'and the friendship does not come back');

-- Realtime
select set_config('realtime.topic', 'connections:' || pg_temp.bilal(), true);
select is_empty($$ select 1 from realtime.messages where extension = 'broadcast' $$, 'she cannot listen to his channel');
select set_config('realtime.topic', 'connections:' || pg_temp.asha(), true);
select isnt_empty($$ select 1 from realtime.messages where extension = 'broadcast' $$, 'she can listen to her own');
select throws_ok($$ insert into realtime.messages (topic, extension) values ('connections:' || pg_temp.asha(), 'broadcast') $$, '42501', null, 'the app cannot send on it');

-- Messages and limits
select pg_temp.act_as_owner();
delete from realtime.messages where topic like 'connections:%';
select pg_temp.act_as(pg_temp.bilal()::text);
select lives_ok($$ select block_user(pg_temp.chitra()) $$, 'Bilal blocks a stranger');
select pg_temp.act_as_owner();
select results_eq($$ select topic, payload::text from realtime.messages where topic like 'connections:%' $$,
  $$ values ('connections:' || pg_temp.bilal(), '{}') $$, 'only the blocker is told, and the message is empty');
insert into friend_requests (sender_id, receiver_id, status)
  select pg_temp.bilal(), pg_temp.asha(), 'cancelled' from generate_series(1, 100);
select pg_temp.act_as(pg_temp.bilal()::text);
select throws_ok($$ select send_friend_request(pg_temp.asha()) $$, 'P0001', 'request_limit', 'there is a daily limit');

-- Signed-out visitors
select set_config('request.jwt.claims', '{"role":"anon"}', true), set_config('role', 'anon', true);
select throws_ok($$ select * from search_users('zz') $$, '42501', null, 'anon cannot search');

select pg_temp.act_as_owner();
select * from finish();
rollback;
