-- Run with: supabase test db
-- More people in a call. Asha knows Bilal, Chitra, Dev and Esha. Esha knows Bilal.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(44);

insert into auth.users (id, phone) values
  ('aaaaaaaa-0000-4000-8000-000000000001', '915550100001'),
  ('bbbbbbbb-0000-4000-8000-000000000002', '915550100002'),
  ('cccccccc-0000-4000-8000-000000000003', '915550100003'),
  ('dddddddd-0000-4000-8000-000000000004', '915550100004'),
  ('eeeeeeee-0000-4000-8000-000000000005', '915550100005');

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

select pg_temp.act_as(pg_temp.asha()::text);
select complete_profile('Asha Tester', 'zz_asha_01', 'Hello', null);
select pg_temp.act_as(pg_temp.bilal()::text);
select complete_profile('Bilal Tester', 'zz_bilal', '', null);
select pg_temp.act_as(pg_temp.chitra()::text);
select complete_profile('Chitra Tester', 'zz_chitra', '', null);
select pg_temp.act_as_owner();
insert into friendships (user_one_id, user_two_id) values
  (pg_temp.asha(), pg_temp.bilal()), (pg_temp.asha(), pg_temp.chitra()),
  (pg_temp.asha(), 'dddddddd-0000-4000-8000-000000000004'), (pg_temp.asha(), 'eeeeeeee-0000-4000-8000-000000000005'),
  (pg_temp.bilal(), 'eeeeeeee-0000-4000-8000-000000000005');
select pg_temp.act_as('dddddddd-0000-4000-8000-000000000004');
select complete_profile('Dev Tester', 'zz_dev_01', '', null);
select pg_temp.act_as('eeeeeeee-0000-4000-8000-000000000005');
select complete_profile('Esha Tester', 'zz_esha_01', '', null);
select pg_temp.act_as_owner();


create function pg_temp.c(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-9000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.told(who uuid) returns bigint language sql security definer as $$ select count(*) from realtime.messages where topic = 'calls:' || who $$;
create function pg_temp.signals(n int) returns boolean language plpgsql as $$
begin
  perform set_config('realtime.topic', 'call:' || pg_temp.c(n), true);
  return private.can_signal_here();
end $$;
grant execute on all functions in schema pg_temp to public;

create function pg_temp.dev() returns uuid language sql immutable as $$ select 'dddddddd-0000-4000-8000-000000000004'::uuid $$;
create function pg_temp.esha() returns uuid language sql immutable as $$ select 'eeeeeeee-0000-4000-8000-000000000005'::uuid $$;
-- The others in a call, as the current person sees them.
create function pg_temp.others(n int) returns text language sql as $$
  select string_agg((m -> 'peer' ->> 'username') || ' ' || (m ->> 'status'), ', ' order by (m ->> 'position')::int)
  from jsonb_array_elements(get_call(pg_temp.c(n)) -> 'members') m $$;
create function pg_temp.mine(n int) returns text language sql as $$ select get_call(pg_temp.c(n)) ->> 'status' $$;
grant execute on all functions in schema pg_temp to public;

-- Adding someone
select pg_temp.act_as(pg_temp.asha()::text);
select start_call(pg_temp.c(1), pg_temp.bilal(), 'video');
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.chitra()) $$, 'P0001', 'call_unavailable', 'nobody is added before the first answer');
select pg_temp.act_as(pg_temp.bilal()::text);
select accept_call(pg_temp.c(1));
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.chitra()) $$, 'P0001', 'calling_unavailable', 'only friends can be added');
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.bilal()) $$, 'P0001', 'calling_unavailable', 'not yourself');
select pg_temp.act_as(pg_temp.chitra()::text);
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.asha()) $$, 'P0001', 'call_unavailable', 'outsiders add nobody');
select pg_temp.act_as(pg_temp.asha()::text);
select is(invite_to_call(pg_temp.c(1), pg_temp.chitra()) ->> 'status', 'active', 'Asha adds Chitra');
select is(pg_temp.others(1), 'zz_bilal active, zz_chitra ringing', 'who rings');
select lives_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.chitra()) $$, 'twice is harmless');
select is(pg_temp.told(pg_temp.chitra()), 1::bigint, 'and rings once');
select pg_temp.act_as(pg_temp.chitra()::text);
select is(get_ringing_call() -> 'peer' ->> 'username', 'zz_asha_01', 'Chitra sees who added her');
select is(get_ringing_call() ->> 'is_caller', 'false', 'as an incoming call');
select is(pg_temp.mine(1), 'ringing', 'that rings');
select is(accept_call(pg_temp.c(1)) ->> 'status', 'active', 'she answers');
select is(pg_temp.others(1), 'zz_asha_01 active, zz_bilal active', 'and meets Bilal, whom she does not know');
select is((get_call(pg_temp.c(1)) ->> 'position')::int, 2, 'she came third');
select ok(pg_temp.signals(1), 'she may signal');
select throws_ok($$ select accept_call(pg_temp.c(1)) $$, 'P0001', 'call_unavailable', 'a second device cannot answer');

-- Limits
select pg_temp.act_as(pg_temp.asha()::text);
select invite_to_call(pg_temp.c(1), pg_temp.dev());
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.esha()) $$, 'P0001', 'call_full', 'four people at most');
select pg_temp.act_as(pg_temp.dev()::text);
select is(end_call(pg_temp.c(1)) ->> 'status', 'declined', 'Dev declines');
select ok(not pg_temp.signals(1), 'and hears nothing');
select pg_temp.act_as(pg_temp.asha()::text);
select is(pg_temp.mine(1), 'active', 'the call goes on');
select is(pg_temp.others(1), 'zz_bilal active, zz_chitra active, zz_dev_01 declined', 'without him');

-- Leaving and coming back
select pg_temp.act_as(pg_temp.bilal()::text);
select is(end_call(pg_temp.c(1)) ->> 'status', 'ended', 'Bilal leaves');
select ok(not pg_temp.signals(1), 'his signals close');
select is(keep_call_alive(pg_temp.c(1)) ->> 'status', 'ended', 'for him it is over');
select is(jsonb_array_length(get_calls()), 1, 'and in his history');
select start_call(pg_temp.c(2), pg_temp.esha(), 'audio');
select pg_temp.act_as(pg_temp.asha()::text);
select is(pg_temp.mine(1), 'active', 'the others go on');
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.bilal()) $$, 'P0001', 'person_busy', 'he is in another call');
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.esha()) $$, 'P0001', 'person_busy', 'so is Esha');
select pg_temp.act_as(pg_temp.bilal()::text);
select end_call(pg_temp.c(2));
select pg_temp.act_as(pg_temp.asha()::text);
select lives_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.bilal()) $$, 'then he can come back');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(accept_call(pg_temp.c(1)) ->> 'status', 'active', 'and does');
select is((get_call(pg_temp.c(1)) ->> 'position')::int, 1, 'in his old place');

-- Blocks
select pg_temp.act_as_owner();
insert into blocked_users (blocker_id, blocked_user_id) values (pg_temp.chitra(), pg_temp.esha());
select pg_temp.act_as(pg_temp.asha()::text);
select throws_ok($$ select invite_to_call(pg_temp.c(1), pg_temp.esha()) $$, 'P0001', 'calling_unavailable', 'nobody meets someone they blocked');
select block_user(pg_temp.bilal());
select is(pg_temp.mine(1), 'ended', 'who blocks someone in the call leaves it');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(pg_temp.mine(1), 'active', 'the others stay');
select is(jsonb_typeof(get_call(pg_temp.c(1)) -> 'members' -> 0 -> 'peer'), 'null', 'and nobody is named to whom they blocked');

-- A phone that vanishes, and the end
select pg_temp.act_as_owner();
update call_members set joined_at = now() - interval '5 minutes', seen_at = now() - interval '3 minutes' where call_id = pg_temp.c(1) and user_id = pg_temp.chitra();
select pg_temp.act_as(pg_temp.bilal()::text);
select is(keep_call_alive(pg_temp.c(1)) ->> 'status', 'ended', 'the last one left is not kept waiting');
select pg_temp.act_as(pg_temp.chitra()::text);
select is(pg_temp.mine(1), 'ended', 'it ended for all');
select is((get_call(pg_temp.c(1)) ->> 'ended_at')::timestamptz, now() - interval '3 minutes', 'for her when she vanished');
select is(jsonb_array_length(get_calls()), 1, 'she has it in her history');
select clear_calls();
select is(get_calls(), '[]'::jsonb, 'until she clears it');

-- An added person who does not answer
select pg_temp.act_as(pg_temp.asha()::text);
select start_call(pg_temp.c(3), pg_temp.chitra(), 'audio');
select pg_temp.act_as(pg_temp.chitra()::text);
select accept_call(pg_temp.c(3));
select pg_temp.act_as(pg_temp.asha()::text);
select invite_to_call(pg_temp.c(3), pg_temp.dev());
select pg_temp.act_as_owner();
update call_members set invited_at = now() - interval '2 minutes' where call_id = pg_temp.c(3) and user_id = pg_temp.dev();
select pg_temp.act_as(pg_temp.asha()::text);
select is(keep_call_alive(pg_temp.c(3)) ->> 'status', 'active', 'the call does not wait for him');
select is(pg_temp.others(3), 'zz_chitra active, zz_dev_01 missed', 'he missed it');
select throws_ok($$ select * from call_members $$, '42501', null, 'the table is closed');
select pg_temp.act_as_owner();
select ok(not has_function_privilege('anon', 'public.invite_to_call(uuid,uuid)', 'execute'), 'signed-out visitors add nobody');
select * from finish();
rollback;
