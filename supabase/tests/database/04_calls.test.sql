-- Run with: supabase test db
-- Asha is a friend of Bilal and of Chitra. Bilal and Chitra are strangers.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(54);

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

select pg_temp.act_as(pg_temp.asha()::text);
select complete_profile('Asha Tester', 'zz_asha_01', 'Hello', null);
select pg_temp.act_as(pg_temp.bilal()::text);
select complete_profile('Bilal Tester', 'zz_bilal', '', null);
select pg_temp.act_as(pg_temp.chitra()::text);
select complete_profile('Chitra Tester', 'zz_chitra', '', null);
select pg_temp.act_as_owner();
insert into friendships (user_one_id, user_two_id) values
  (pg_temp.asha(), pg_temp.bilal()), (pg_temp.asha(), pg_temp.chitra());


create function pg_temp.c(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-9000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.told(who uuid) returns bigint language sql security definer as $$ select count(*) from realtime.messages where topic = 'calls:' || who $$;
create function pg_temp.signals(n int) returns boolean language plpgsql as $$
begin
  perform set_config('realtime.topic', 'call:' || pg_temp.c(n), true);
  return private.can_signal_here();
end $$;
grant execute on all functions in schema pg_temp to public;

-- Who may call
select pg_temp.act_as(pg_temp.bilal()::text);
select throws_ok($$ select start_call(pg_temp.c(1), pg_temp.chitra(), 'audio') $$, 'P0001', 'calling_unavailable', 'strangers cannot call');
select throws_ok($$ select start_call(pg_temp.c(1), pg_temp.bilal(), 'audio') $$, 'P0001', 'calling_unavailable', 'nor can you call yourself');
select throws_ok($$ select start_call(pg_temp.c(1), pg_temp.asha(), 'fax') $$, 'P0001', 'call_unavailable', 'only audio and video exist');
select throws_ok($$ select * from calls $$, '42501', null, 'the table cannot be read directly');
select throws_ok($$ insert into calls (id, caller_id, callee_id, call_type) values (pg_temp.c(9), pg_temp.asha(), pg_temp.bilal(), 'audio') $$, '42501', null, 'nor written');

-- Ringing
select pg_temp.act_as(pg_temp.asha()::text);
select is(start_call(pg_temp.c(1), pg_temp.bilal(), 'video') ->> 'status', 'ringing', 'a friend rings');
select is(start_call(pg_temp.c(1), pg_temp.bilal(), 'video') ->> 'status', 'ringing', 'asking again is harmless');
select is(pg_temp.told(pg_temp.bilal()), 1::bigint, 'and the other person is told once');
select is(get_ringing_call(), null, 'the caller is not rung');
select throws_ok($$ select accept_call(pg_temp.c(1)) $$, 'P0001', 'call_unavailable', 'the caller cannot answer');
select throws_ok($$ select start_call(pg_temp.c(2), pg_temp.chitra(), 'audio') $$, 'P0001', 'already_calling', 'one call at a time');
select ok(pg_temp.signals(1), 'the caller may signal');
select pg_temp.act_as(pg_temp.bilal()::text);
select is((get_ringing_call() ->> 'id')::uuid, pg_temp.c(1), 'the friend sees who rings');
select is(get_ringing_call() -> 'peer' ->> 'display_name', 'Asha Tester', 'with the name');
select is(get_ringing_call() ->> 'is_caller', 'false', 'and the direction');
select ok(pg_temp.signals(1), 'the friend may signal');
select throws_ok($$ select start_call(pg_temp.c(3), pg_temp.asha(), 'audio') $$, 'P0001', 'already_calling', 'calling back while it rings does not make a second call');
select pg_temp.act_as(pg_temp.chitra()::text);
select is(get_call(pg_temp.c(1)), null, 'others cannot see the call');
select ok(not pg_temp.signals(1), 'nor listen to its signals');
select throws_ok($$ select accept_call(pg_temp.c(1)) $$, 'P0001', 'call_unavailable', 'nor answer it');
select throws_ok($$ select end_call(pg_temp.c(1)) $$, 'P0001', 'call_unavailable', 'nor end it');
select throws_ok($$ select keep_call_alive(pg_temp.c(1)) $$, 'P0001', 'call_unavailable', 'nor keep it open');
select throws_ok($$ select start_call(pg_temp.c(1), pg_temp.asha(), 'audio') $$, 'P0001', 'call_unavailable', 'nor take over its id');
select is(start_call(pg_temp.c(4), pg_temp.asha(), 'audio') ->> 'status', 'busy', 'someone in a call is busy');

-- Talking
select pg_temp.act_as(pg_temp.bilal()::text);
select is(accept_call(pg_temp.c(1)) ->> 'status', 'active', 'the friend answers');
select throws_ok($$ select accept_call(pg_temp.c(1)) $$, 'P0001', 'call_unavailable', 'a second device cannot answer too');
select is(get_ringing_call(), null, 'the ringing stops');
select is(get_calls(), '[]'::jsonb, 'a running call is not in the history');
select is(keep_call_alive(pg_temp.c(1)) ->> 'status', 'active', 'signs of life are accepted');
select is(end_call(pg_temp.c(1)) ->> 'status', 'ended', 'either side hangs up');
select ok(not pg_temp.signals(1), 'which closes the signals');
select pg_temp.act_as(pg_temp.asha()::text);
select is(keep_call_alive(pg_temp.c(1)) ->> 'status', 'ended', 'the other side learns it');
select is(end_call(pg_temp.c(1)) ->> 'status', 'ended', 'hanging up twice is harmless');
select is(jsonb_array_length(get_calls()), 2, 'the history has both calls');

-- Unanswered
select start_call(pg_temp.c(5), pg_temp.bilal(), 'audio');
select is(end_call(pg_temp.c(5)) ->> 'status', 'missed', 'giving up leaves a missed call');
select start_call(pg_temp.c(6), pg_temp.bilal(), 'audio');
select pg_temp.act_as(pg_temp.bilal()::text);
select throws_ok($$ select accept_call(pg_temp.c(5)) $$, 'P0001', 'call_unavailable', 'an old call cannot be answered');
select is(end_call(pg_temp.c(6)) ->> 'status', 'declined', 'the friend declines');

-- Phones that vanish
select pg_temp.act_as(pg_temp.asha()::text);
select start_call(pg_temp.c(7), pg_temp.bilal(), 'audio');
select pg_temp.act_as_owner();
update call_members set invited_at = now() - interval '2 minutes', seen_at = now() - interval '2 minutes', joined_at = case when position = 0 then now() - interval '2 minutes' end where call_id = pg_temp.c(7);
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_ringing_call(), null, 'nothing rings forever');
select throws_ok($$ select accept_call(pg_temp.c(7)) $$, 'P0001', 'call_unavailable', 'nor can it be answered late');
select is(start_call(pg_temp.c(8), pg_temp.asha(), 'audio') ->> 'status', 'ringing', 'and it does not block new calls');
select is(get_call(pg_temp.c(7)) ->> 'status', 'missed', 'it counts as missed');
select pg_temp.act_as(pg_temp.asha()::text);
select accept_call(pg_temp.c(8));
select pg_temp.act_as_owner();
update calls set answered_at = now() - interval '5 minutes' where id = pg_temp.c(8);
update call_members set joined_at = now() - interval '5 minutes', seen_at = case when position = 0 then now() - interval '3 minutes' else now() end where call_id = pg_temp.c(8);
select pg_temp.act_as(pg_temp.asha()::text);
select get_calls();
select is(get_call(pg_temp.c(8)) ->> 'status', 'ended', 'a call with a lost side ends');
select is((get_call(pg_temp.c(8)) ->> 'ended_at')::timestamptz, now() - interval '3 minutes', 'at the last sign of life');

-- Clearing
select clear_calls();
select is(get_calls(), '[]'::jsonb, 'clearing empties the own list');
select pg_temp.act_as(pg_temp.bilal()::text);
select cmp_ok(jsonb_array_length(get_calls()), '>', 0, 'not the list of the other person');
select is(jsonb_array_length(get_calls(null, 2)), 2, 'the history comes in pages');

-- Blocking
select start_call(pg_temp.c(10), pg_temp.asha(), 'audio');
select pg_temp.act_as(pg_temp.asha()::text);
select accept_call(pg_temp.c(10));
select block_user(pg_temp.bilal());
select is(get_call(pg_temp.c(10)) ->> 'status', 'ended', 'a block hangs up');
select pg_temp.act_as(pg_temp.bilal()::text);
select throws_ok($$ select start_call(pg_temp.c(11), pg_temp.asha(), 'audio') $$, 'P0001', 'calling_unavailable', 'and prevents new calls');
select is(get_call(pg_temp.c(10)) ->> 'can_call', 'false', 'the history says so');
select is(jsonb_typeof(get_call(pg_temp.c(10)) -> 'peer'), 'null', 'without naming who blocked');

-- Limits and visitors
select pg_temp.act_as_owner();
insert into calls (id, caller_id, callee_id, call_type, status, ended_at)
select gen_random_uuid(), pg_temp.asha(), pg_temp.chitra(), 'audio', 'missed', now() from generate_series(1, 30);
select pg_temp.act_as(pg_temp.asha()::text);
select throws_ok($$ select start_call(pg_temp.c(12), pg_temp.chitra(), 'audio') $$, 'P0001', 'call_limit', 'endless calling is stopped');
select pg_temp.act_as_owner();
select ok(not has_function_privilege('anon', 'public.start_call(uuid,uuid,text)', 'execute'), 'signed-out visitors cannot call');
select ok(not has_function_privilege('authenticated', 'private.close_stale_calls(uuid[])', 'execute'), 'helpers are private');
select ok((select relrowsecurity from pg_class where oid = 'public.calls'::regclass), 'row level security is on');
select * from finish();
rollback;
