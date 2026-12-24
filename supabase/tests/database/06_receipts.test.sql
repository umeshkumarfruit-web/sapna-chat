-- Run with: supabase test db
-- Receipts with their times, and deleting a chat.
-- Asha writes to Bilal. Chitra is another friend of Asha.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(30);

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
create function pg_temp.m(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create temp table ids (name text primary key, id uuid);
grant select, insert on ids to public;
create function pg_temp.chat(who text) returns uuid language sql stable as $$ select id from ids where name = who $$;
create function pg_temp.receipt(n int) returns jsonb language sql as $$ select get_message_receipt(pg_temp.m(n)) $$;
create function pg_temp.ticks() returns text language sql as $$ select (c ->> 'peer_delivered_seq') || '/' || (c ->> 'peer_read_seq') from get_conversation(pg_temp.chat('ab')) c $$;
create temp table push (n int, key text);
grant select on push to public;
grant execute on all functions in schema pg_temp to public;

select pg_temp.act_as(pg_temp.asha()::text);
select complete_profile('Asha Tester', 'zz_asha_01', 'Hello', null);
select pg_temp.act_as(pg_temp.bilal()::text);
select complete_profile('Bilal Tester', 'zz_bilal', '', null);
select register_push_token('token-of-bilal-1234567890', 'android');
select pg_temp.act_as(pg_temp.chitra()::text);
select complete_profile('Chitra Tester', 'zz_chitra', '', null);
select pg_temp.act_as_owner();
insert into friendships (user_one_id, user_two_id) values
  (pg_temp.asha(), pg_temp.bilal()), (pg_temp.asha(), pg_temp.chitra());
select pg_temp.act_as(pg_temp.asha()::text);
insert into ids select 'ab', (open_conversation(pg_temp.bilal()) ->> 'id')::uuid;
select send_message(pg_temp.m(1), pg_temp.chat('ab'), 'text', 'One');
select is(pg_temp.receipt(1), '{}'::jsonb, 'a phone without internet: nothing yet');
select is(pg_temp.ticks(), '0/0', 'one tick');

-- The notification arrives while the app is closed
select pg_temp.act_as_owner();
insert into push select 1, reply_key from get_push_messages(pg_temp.m(1));
select set_config('role', 'anon', true);
select throws_ok($$ select delivered_from_notification('wrong') $$, 'P0001', 'message_unavailable', 'a wrong key says nothing');
select throws_ok($$ select get_message_receipt(pg_temp.m(1)) $$, '42501', null, 'times are for signed-in people');
select lives_ok($$ select delivered_from_notification((select key from push where n = 1)) $$, 'the key reports the arrival');
select lives_ok($$ select delivered_from_notification((select key from push where n = 1)) $$, 'twice does no harm');
select pg_temp.act_as(pg_temp.asha()::text);
select is(pg_temp.ticks(), '1/0', 'two ticks, not read');
select isnt(pg_temp.receipt(1) ->> 'delivered_at', null, 'the time it arrived');
select is(pg_temp.receipt(1) ->> 'read_at', null, 'no time of reading');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_conversation(pg_temp.chat('ab')) ->> 'unread', '1', 'for Bilal it stays unread');

-- Reading
select mark_read(pg_temp.chat('ab'), 1);
select throws_ok($$ select pg_temp.receipt(1) $$, 'P0001', 'message_unavailable', 'only the sender may ask');
select pg_temp.act_as(pg_temp.chitra()::text);
select throws_ok($$ select pg_temp.receipt(1) $$, 'P0001', 'message_unavailable', 'and no stranger');
select pg_temp.act_as(pg_temp.asha()::text);
select is(pg_temp.ticks(), '1/1', 'read');
select isnt(pg_temp.receipt(1) ->> 'read_at', null, 'the time of reading');
update user_settings set read_receipts_enabled = false where user_id = pg_temp.asha();
select is(pg_temp.receipt(1) ->> 'read_at', null, 'who hides theirs sees none');
select isnt(pg_temp.receipt(1) ->> 'delivered_at', null, 'but still the arrival');
update user_settings set read_receipts_enabled = true where user_id = pg_temp.asha();

-- Deleting a chat
create function pg_temp.listed() returns text language sql as $$ select get_conversation(pg_temp.chat('ab')) ->> 'is_listed' $$;
select is(pg_temp.listed(), 'true', 'the chat is on the list');
select set_conversation_flags(pg_temp.chat('ab'), pinned => true);
select lives_ok($$ select delete_conversation(pg_temp.chat('ab')) $$, 'Asha deletes it');
select is(pg_temp.listed(), 'false', 'it left her list');
select is(get_messages(pg_temp.chat('ab')), '[]'::jsonb, 'without its messages');
select is(get_conversation(pg_temp.chat('ab')) ->> 'is_pinned', 'false', 'and is not pinned');
select pg_temp.act_as(pg_temp.chitra()::text);
select throws_ok($$ select delete_conversation(pg_temp.chat('ab')) $$, 'P0001', 'conversation_unavailable', 'strangers cannot delete it');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(pg_temp.listed(), 'true', 'Bilal keeps the chat');
select is(jsonb_array_length(get_messages(pg_temp.chat('ab'))), 1, 'and its messages');
select pg_temp.act_as(pg_temp.asha()::text);

-- Without shared receipts, and after a block
select send_message(pg_temp.m(2), pg_temp.chat('ab'), 'text', 'Two');
select is(pg_temp.listed(), 'true', 'a new message brings the chat back');
select is(jsonb_array_length(get_messages(pg_temp.chat('ab'))), 1, 'with nothing older');
select pg_temp.act_as(pg_temp.bilal()::text);
update user_settings set read_receipts_enabled = false where user_id = pg_temp.bilal();
select mark_read(pg_temp.chat('ab'), 2);
select pg_temp.act_as(pg_temp.asha()::text);
select is(pg_temp.receipt(2) ->> 'read_at', null, 'Bilal keeps his reading to himself');
select isnt(pg_temp.receipt(2) ->> 'delivered_at', null, 'it only shows as delivered');
select send_message(pg_temp.m(3), pg_temp.chat('ab'), 'text', 'Three');
select pg_temp.act_as_owner();
insert into push select 3, reply_key from get_push_messages(pg_temp.m(3));
insert into blocked_users (blocker_id, blocked_user_id) values (pg_temp.bilal(), pg_temp.asha());
select set_config('role', 'anon', true);
select lives_ok($$ select delivered_from_notification((select key from push where n = 3)) $$, 'after a block the key is quiet');
select pg_temp.act_as_owner();
select is_empty($$ select 1 from message_receipts where message_id = pg_temp.m(3) $$, 'and tells nobody');

select * from finish();
rollback;
