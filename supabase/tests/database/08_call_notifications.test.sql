-- Run with: supabase test db
-- Calls that ring while the app is closed. Asha calls Bilal.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(19);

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
create function pg_temp.asha() returns uuid language sql immutable as $$ select 'aaaaaaaa-0000-4000-8000-000000000001'::uuid $$;
create function pg_temp.bilal() returns uuid language sql immutable as $$ select 'bbbbbbbb-0000-4000-8000-000000000002'::uuid $$;
create function pg_temp.c(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-9000-' || lpad(n::text, 12, '0'))::uuid $$;
create temp table keys (n int, key text);
grant select on keys to public;
grant execute on all functions in schema pg_temp to public;

select pg_temp.act_as(pg_temp.asha()::text);
select complete_profile('Asha Tester', 'zz_asha_01', 'Hello', null);
select pg_temp.act_as(pg_temp.bilal()::text);
select complete_profile('Bilal Tester', 'zz_bilal', '', null);
select register_push_token('token-of-bilal-1234567890', 'android');
select pg_temp.act_as_owner();
insert into friendships (user_one_id, user_two_id) values (pg_temp.asha(), pg_temp.bilal());

select pg_temp.act_as(pg_temp.asha()::text);
select lives_ok($$ select start_call(pg_temp.c(1), pg_temp.bilal(), 'video') $$, 'Asha calls');
select throws_ok($$ select * from get_call_pushes(pg_temp.c(1), pg_temp.bilal()) $$, '42501', null, 'only the server prepares notifications');
select throws_ok($$ select * from private.push_call_keys $$, '42501', null, 'the keys cannot be read');

select pg_temp.act_as_owner();
select results_eq(
  $$ select token, call_type, title, is_ringing, call_key is not null from get_call_pushes(pg_temp.c(1), pg_temp.bilal()) $$,
  $$ values ('token-of-bilal-1234567890', 'video', 'Asha Tester', true, true) $$, 'Bilal''s phone rings');
select is_empty($$ select 1 from get_call_pushes(pg_temp.c(1), pg_temp.asha()) $$, 'the caller''s does not');
insert into keys select 1, call_key from get_call_pushes(pg_temp.c(1), pg_temp.bilal());
select is((select count(*) from private.push_call_keys where key_hash = sha256(convert_to((select key from keys where n = 1), 'UTF8'))), 1::bigint, 'only a hash is kept');

set local role anon;
select throws_ok($$ select decline_from_notification('wrong') $$, 'P0001', 'call_unavailable', 'a wrong key declines nothing');
select lives_ok($$ select decline_from_notification((select key from keys where n = 1)) $$, 'the key declines without a session');
select pg_temp.act_as(pg_temp.asha()::text);
select is(get_call(pg_temp.c(1)) ->> 'status', 'declined', 'the caller sees it');
select pg_temp.act_as_owner();
select results_eq(
  $$ select is_ringing, call_key from get_call_pushes(pg_temp.c(1), pg_temp.bilal()) $$,
  $$ values (false, null::text) $$, 'and the phone is told to stop');

select pg_temp.act_as(pg_temp.asha()::text);
select start_call(pg_temp.c(2), pg_temp.bilal(), 'audio');
select pg_temp.act_as_owner();
insert into keys select 2, call_key from get_call_pushes(pg_temp.c(2), pg_temp.bilal());
select pg_temp.act_as(pg_temp.bilal()::text);
select accept_call(pg_temp.c(2));
set local role anon;
select lives_ok($$ select decline_from_notification((select key from keys where n = 2)) $$, 'too late to decline');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_call(pg_temp.c(2)) ->> 'status', 'active', 'an answered call goes on');
select end_call(pg_temp.c(2));

select pg_temp.act_as(pg_temp.asha()::text);
select start_call(pg_temp.c(3), pg_temp.bilal(), 'audio');
select pg_temp.act_as_owner();
insert into keys select 3, call_key from get_call_pushes(pg_temp.c(3), pg_temp.bilal());
update private.push_call_keys set expires_at = now() - interval '1 second';
set local role anon;
select throws_ok($$ select decline_from_notification((select key from keys where n = 3)) $$, 'P0001', 'call_unavailable', 'an old key is worthless');
select pg_temp.act_as_owner();
insert into keys select 4, call_key from get_call_pushes(pg_temp.c(3), pg_temp.bilal());
select is((select count(*) from private.push_call_keys where expires_at < now()), 0::bigint, 'old keys are removed');
update user_settings set notification_enabled = false where user_id = pg_temp.bilal();
select is_empty($$ select 1 from get_call_pushes(pg_temp.c(3), pg_temp.bilal()) $$, 'notifications off means quiet');
update user_settings set notification_enabled = true where user_id = pg_temp.bilal();
update call_members set invited_at = now() - interval '2 minutes' where call_id = pg_temp.c(3) and user_id = pg_temp.bilal();
select is((select is_ringing from get_call_pushes(pg_temp.c(3), pg_temp.bilal())), false, 'a late push does not ring');
select pg_temp.act_as(pg_temp.bilal()::text);
select remove_push_token('token-of-bilal-1234567890');
set local role anon;
select throws_ok($$ select decline_from_notification((select key from keys where n = 4)) $$, 'P0001', 'call_unavailable', 'signing out ends the key');
select pg_temp.act_as_owner();
select is((select count(*) from pg_trigger where tgfoid = 'private.announce_call()'::regprocedure), 2::bigint, 'ringing is announced');
select ok(has_function_privilege('service_role', 'public.get_call_pushes(uuid, uuid)', 'execute'), 'the server may ask');
select * from finish();
rollback;
