-- Run with: supabase test db
-- Asha writes with Bilal and with Chitra. Bilal and Chitra are strangers.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(113);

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

-- Short names for ids: m(1), m(2) ... are messages.
create function pg_temp.m(n int) returns uuid language sql immutable as $$ select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create temp table ids (name text primary key, id uuid);
grant select, insert on ids to public;
create function pg_temp.chat(who text) returns uuid language sql stable as $$ select id from ids where name = who $$;
create function pg_temp.unread() returns int language sql as $$ select (get_conversation(pg_temp.chat('ab')) ->> 'unread')::int $$;
grant execute on all functions in schema pg_temp to public;

-- Conversations
select pg_temp.act_as(pg_temp.bilal()::text);
select throws_ok($$ select open_conversation(pg_temp.chitra()) $$, 'P0001', 'messaging_unavailable', 'strangers cannot open a chat');
select throws_ok($$ select open_conversation(pg_temp.bilal()) $$, 'P0001', 'user_unavailable', 'nor a chat with yourself');
insert into ids select 'ab', (open_conversation(pg_temp.asha()) ->> 'id')::uuid;
select pg_temp.act_as(pg_temp.asha()::text);
select is((open_conversation(pg_temp.bilal()) ->> 'id')::uuid, pg_temp.chat('ab'), 'both people get the same conversation');
insert into ids select 'ac', (open_conversation(pg_temp.chitra()) ->> 'id')::uuid;
select is(get_conversations(), '[]'::jsonb, 'an empty chat is not listed');

-- Sending
select is(send_message(pg_temp.m(1), pg_temp.chat('ab'), 'text', '  Hello Bilal ') ->> 'content', 'Hello Bilal', 'a message is trimmed and saved');
select is((send_message(pg_temp.m(1), pg_temp.chat('ab'), 'text', 'Hello Bilal') ->> 'seq')::int, 1, 'sending it again changes nothing');
select is(jsonb_array_length(get_messages(pg_temp.chat('ab'))), 1, 'so it exists once');
select throws_ok($$ select send_message(pg_temp.m(2), pg_temp.chat('ab'), 'text', '   ') $$, 'P0001', 'message_invalid', 'empty text is refused');
select throws_ok($$ select send_message(pg_temp.m(2), pg_temp.chat('ab'), 'text', repeat('x', 4001)) $$, 'P0001', 'message_invalid', 'very long text is refused');
select throws_ok($$ select send_message(pg_temp.m(2), pg_temp.chat('ab'), 'system', 'I am the system') $$, 'P0001', 'message_invalid', 'nobody can write as the system');
select throws_ok($$ select send_message(pg_temp.m(2), pg_temp.chat('ab'), 'image', null) $$, 'P0001', 'message_invalid', 'a photo needs a file');

-- Strangers
select pg_temp.act_as(pg_temp.chitra()::text);
select throws_ok($$ select get_messages(pg_temp.chat('ab')) $$, 'P0001', 'conversation_unavailable', 'a stranger cannot read');
select throws_ok($$ select get_message_changes(pg_temp.chat('ab'), 0) $$, 'P0001', 'conversation_unavailable', 'nor follow changes');
select is(get_conversation(pg_temp.chat('ab')), null, 'nor see the conversation');
select throws_ok($$ select send_message(pg_temp.m(2), pg_temp.chat('ab'), 'text', 'Hi') $$, 'P0001', 'conversation_unavailable', 'nor write');
select throws_ok($$ select send_message(pg_temp.m(1), pg_temp.chat('ac'), 'text', 'Hi') $$, 'P0001', 'message_invalid', 'a taken id reveals nothing');
select throws_ok($$ select set_reaction(pg_temp.m(1), '👍') $$, 'P0001', 'message_unavailable', 'nor react');
select throws_ok($$ select edit_message(pg_temp.m(1), 'x') $$, 'P0001', 'message_unavailable', 'nor edit');
select throws_ok($$ select delete_message_for_everyone(pg_temp.m(1)) $$, 'P0001', 'message_unavailable', 'nor delete');
select throws_ok($$ select forward_message(pg_temp.m(1), pg_temp.m(2), pg_temp.chat('ac')) $$, 'P0001', 'message_unavailable', 'nor forward');
select throws_ok($$ select send_message(pg_temp.m(2), pg_temp.chat('ac'), 'text', 'Hi', pg_temp.m(1)) $$, 'P0001', 'message_unavailable', 'nor quote');
select throws_ok($$ select mark_read(pg_temp.chat('ab'), 1) $$, 'P0001', 'conversation_unavailable', 'nor mark as read');
select throws_ok($$ select set_conversation_flags(pg_temp.chat('ab'), true) $$, 'P0001', 'conversation_unavailable', 'nor pin');
select is(search_messages('hello'), '[]'::jsonb, 'nor find it');
select throws_ok($$ select * from messages $$, '42501', null, 'the tables are closed');
select throws_ok($$ select * from conversation_members $$, '42501', null, 'all of them');
select throws_ok($$ insert into message_reactions (message_id, user_id, emoji) values (pg_temp.m(1), pg_temp.chitra(), '👍') $$, '42501', null, 'for writing too');
select throws_ok($$ select private.message_json(null, null) $$, '42501', null, 'internal functions are closed');
select throws_ok($$ select list_abandoned_chat_media() $$, '42501', null, 'the cleaning list is for the server');

-- Delivered and read
select pg_temp.act_as(pg_temp.asha()::text);
select is((get_conversation(pg_temp.chat('ab')) ->> 'peer_delivered_seq')::int, 0, 'not delivered yet');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(pg_temp.unread(), 1, 'Bilal has one unread message');
select mark_delivered();
select pg_temp.act_as(pg_temp.asha()::text);
select results_eq($$ select (c ->> 'peer_delivered_seq')::int, (c ->> 'peer_read_seq')::int from get_conversation(pg_temp.chat('ab')) c $$, $$ values (1, 0) $$, 'delivered, not read');
select pg_temp.act_as(pg_temp.bilal()::text);
select mark_read(pg_temp.chat('ab'), 999);
select is(pg_temp.unread(), 0, 'read');
select pg_temp.act_as(pg_temp.asha()::text);
select is((get_conversation(pg_temp.chat('ab')) ->> 'peer_read_seq')::int, 1, 'Asha sees it, and never more than exists');
select pg_temp.act_as(pg_temp.bilal()::text);
update user_settings set read_receipts_enabled = false where user_id = pg_temp.bilal();
select pg_temp.act_as(pg_temp.asha()::text);
select send_message(pg_temp.m(3), pg_temp.chat('ab'), 'text', 'Second');
select pg_temp.act_as(pg_temp.bilal()::text);
select mark_read(pg_temp.chat('ab'), 2);
select is(pg_temp.unread(), 0, 'read without receipts');
select is((get_conversation(pg_temp.chat('ab')) ->> 'peer_read_seq')::int, 0, 'and he no longer sees the receipts of others');
select pg_temp.act_as(pg_temp.asha()::text);
select results_eq($$ select (c ->> 'peer_delivered_seq')::int, (c ->> 'peer_read_seq')::int from get_conversation(pg_temp.chat('ab')) c $$, $$ values (2, 1) $$, 'Asha only learns that it was delivered');
select pg_temp.act_as_owner();
select is((select read_at from message_receipts where message_id = pg_temp.m(3)), null, 'and the time was not stored');
select pg_temp.act_as(pg_temp.bilal()::text);
update user_settings set read_receipts_enabled = true where user_id = pg_temp.bilal();

-- Reply, edit, react
select is(send_message(pg_temp.m(4), pg_temp.chat('ab'), 'text', 'Answer', pg_temp.m(1)) #>> '{reply,content}', 'Hello Bilal', 'a reply carries its original');
select throws_ok($$ select edit_message(pg_temp.m(1), 'Changed') $$, 'P0001', 'message_unavailable', 'you cannot edit what others wrote');
select isnt(edit_message(pg_temp.m(4), 'Better answer') ->> 'edited_at', null, 'your own you can');
select throws_ok($$ select edit_message(pg_temp.m(4), ' ') $$, 'P0001', 'message_invalid', 'but not to nothing');
select is(jsonb_array_length(set_reaction(pg_temp.m(1), '👍') -> 'reactions'), 1, 'a reaction');
select is(set_reaction(pg_temp.m(1), '❤️') -> 'reactions', jsonb_build_array(jsonb_build_object('user_id', pg_temp.bilal(), 'emoji', '❤️')), 'another one replaces it');
select throws_ok($$ select set_reaction(pg_temp.m(1), 'hello') $$, 'P0001', 'message_invalid', 'words are not reactions');
select is(set_reaction(pg_temp.m(1), null) -> 'reactions', null, 'and it can be taken back');
select pg_temp.act_as_owner();
update messages set created_at = now() - interval '16 minutes' where id = pg_temp.m(4);
select pg_temp.act_as(pg_temp.bilal()::text);
select throws_ok($$ select edit_message(pg_temp.m(4), 'Late') $$, 'P0001', 'edit_expired', 'editing ends after 15 minutes');

-- Catching up
select is((select jsonb_agg(m ->> 'id') from jsonb_array_elements(get_message_changes(pg_temp.chat('ab'),
  (get_conversation(pg_temp.chat('ab')) ->> 'version')::bigint - 1)) m), jsonb_build_array(pg_temp.m(1)), 'a device can ask for only the newest change');

-- Pages, search
select is((get_messages(pg_temp.chat('ab'), null, 1) #>> '{0,seq}')::int, 3, 'the newest page');
select is((get_messages(pg_temp.chat('ab'), 3, 1) #>> '{0,seq}')::int, 2, 'the page before it');
select is(jsonb_array_length(get_messages(pg_temp.chat('ab'), 1)), 0, 'and the end');
select is(jsonb_array_length(search_messages('HELLO')), 1, 'search ignores case');
select is(jsonb_array_length(search_messages('%%')), 0, 'and "%" is not a wildcard');

-- Deleting
select lives_ok($$ select delete_messages_for_me(array[pg_temp.m(1)]) $$, 'Bilal deletes a message for himself');
select is(jsonb_array_length(get_messages(pg_temp.chat('ab'))), 2, 'it is gone for him');
select is(get_messages(pg_temp.chat('ab')) #>> '{0,reply,unavailable}', 'true', 'and his reply no longer shows it');
select pg_temp.act_as(pg_temp.asha()::text);
select is(jsonb_array_length(get_messages(pg_temp.chat('ab'))), 3, 'but Asha still has it');
select throws_ok($$ select delete_message_for_everyone(pg_temp.m(4)) $$, 'P0001', 'message_unavailable', 'only the writer deletes for everyone');
select is(delete_message_for_everyone(pg_temp.m(1)) ?| array['content', 'reactions', 'media', 'reply'], false, 'nothing is left of it');
select pg_temp.act_as_owner();
select is((select content from messages where id = pg_temp.m(1)), null, 'not even in the table');
update messages set created_at = now() - interval '25 hours' where id = pg_temp.m(3);
select pg_temp.act_as(pg_temp.asha()::text);
select throws_ok($$ select delete_message_for_everyone(pg_temp.m(3)) $$, 'P0001', 'delete_expired', 'after a day it stays');
select throws_ok($$ select forward_message(pg_temp.m(1), pg_temp.m(5), pg_temp.chat('ac')) $$, 'P0001', 'message_unavailable', 'a deleted message cannot be forwarded');

-- Files
select throws_ok($$ select send_message(pg_temp.m(6), pg_temp.chat('ab'), 'image', null, null, '{"extension":"jpg","file_name":"a.jpg"}') $$, 'P0001', 'media_invalid', 'a file must be uploaded first');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('chat-media', pg_temp.chat('ab') || '/' || pg_temp.bilal() || '/' || pg_temp.m(6) || '.jpg') $$, '42501', null, 'not in the folder of someone else');
select lives_ok($$ insert into storage.objects (bucket_id, name, metadata) values ('chat-media', pg_temp.chat('ab') || '/' || pg_temp.asha() || '/' || pg_temp.m(6) || '.jpg', '{"mimetype":"image/jpeg","size":1234}') $$, 'Asha uploads a photo');
select throws_ok($$ select send_message(pg_temp.m(6), pg_temp.chat('ab'), 'video', null, null, '{"extension":"jpg"}') $$, 'P0001', 'media_invalid', 'a photo is not a video');
select pg_temp.act_as(pg_temp.bilal()::text);
select is_empty($$ select 1 from storage.objects where bucket_id = 'chat-media' $$, 'Bilal cannot open it before it is sent');
select pg_temp.act_as(pg_temp.asha()::text);
select results_eq($$ select (m #>> '{media,size_bytes}')::int, m #>> '{media,file_name}' from send_message(pg_temp.m(6), pg_temp.chat('ab'), 'image', 'Look', null, '{"extension":"jpg","file_name":"../a.jpg","width":10,"height":20,"size_bytes":1}') m $$, $$ values (1234, '..a.jpg') $$, 'size comes from storage, and the name is harmless');
select pg_temp.act_as(pg_temp.bilal()::text);
select isnt_empty($$ select 1 from storage.objects where bucket_id = 'chat-media' $$, 'now Bilal can open it');
select pg_temp.act_as(pg_temp.chitra()::text);
select is_empty($$ select 1 from storage.objects where bucket_id = 'chat-media' $$, 'Chitra cannot');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('chat-media', pg_temp.chat('ab') || '/' || pg_temp.chitra() || '/' || pg_temp.m(7) || '.jpg') $$, '42501', null, 'nor upload into their chat');
select pg_temp.act_as(pg_temp.asha()::text);
select is(forward_message(pg_temp.m(6), pg_temp.m(8), pg_temp.chat('ac')) ->> 'forwarded', 'true', 'Asha forwards it');
select pg_temp.act_as(pg_temp.chitra()::text);
select isnt_empty($$ select 1 from storage.objects where bucket_id = 'chat-media' $$, 'then Chitra can open it');
select is(get_messages(pg_temp.chat('ac')) #>> '{0,sender_id}', pg_temp.asha()::text, 'and sees who forwarded it, not where it came from');
select pg_temp.act_as(pg_temp.asha()::text);
select delete_message_for_everyone(pg_temp.m(6));
select pg_temp.act_as(pg_temp.bilal()::text);
select is_empty($$ select 1 from storage.objects where bucket_id = 'chat-media' $$, 'after a delete for everyone the file is closed again');
select pg_temp.act_as_owner();
update storage.objects set created_at = now() - interval '2 days' where bucket_id = 'chat-media';
select is_empty($$ select * from list_abandoned_chat_media() $$, 'a file that a copy still uses is not abandoned');
delete from messages where id = pg_temp.m(8);
select isnt_empty($$ select * from list_abandoned_chat_media() $$, 'without any message it is');

-- Pin, archive, clear
select pg_temp.act_as(pg_temp.bilal()::text);
select set_conversation_flags(pg_temp.chat('ab'), true, true);
select results_eq($$ select c ->> 'is_pinned', c ->> 'is_archived', c ->> 'is_muted' from get_conversation(pg_temp.chat('ab')) c $$, $$ values ('true', 'true', 'false') $$, 'flags are saved');
select pg_temp.act_as(pg_temp.asha()::text);
select is(get_conversation(pg_temp.chat('ab')) ->> 'is_pinned', 'false', 'for him alone');
select send_message(pg_temp.m(9), pg_temp.chat('ab'), 'text', 'Third');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_conversation(pg_temp.chat('ab')) ->> 'is_archived', 'true', 'a new message leaves the chat archived');
update user_settings set keep_archived = false where user_id = pg_temp.bilal();
select register_push_token('token-of-bilal-1234567890', 'android');
select throws_ok($$ select * from private.push_reply_keys $$, '42501', null, 'reply keys cannot be read');
select throws_ok($$ select * from push_tokens $$, '42501', null, 'push tokens cannot be read');
select throws_ok($$ select * from get_push_messages(pg_temp.m(9)) $$, '42501', null, 'and only the server prepares notifications');
select pg_temp.act_as(pg_temp.asha()::text);
select send_message(pg_temp.m(13), pg_temp.chat('ab'), 'text', 'Fourth');
select pg_temp.act_as_owner();
select results_eq($$ select title, body from get_push_messages(pg_temp.m(13)) $$, $$ values ('Asha Tester', 'Fourth') $$, 'a notification names the sender');
-- Answering from the notification, on a phone without a session
create temp table reply (key text);
grant select on reply to public;
insert into reply select reply_key from get_push_messages(pg_temp.m(13));
select is((select count(*) from private.push_reply_keys where key_hash = sha256(convert_to((select key from reply), 'UTF8'))), 1::bigint, 'only a hash of the key is kept');
select set_config('role', 'anon', true);
select throws_ok($$ select reply_from_notification('wrong', pg_temp.m(20), 'Hi') $$, 'P0001', 'message_unavailable', 'a wrong key opens nothing');
select throws_ok($$ select reply_from_notification((select key from reply), pg_temp.m(20), '  ') $$, 'P0001', 'message_invalid', 'an empty answer is refused');
select lives_ok($$ select reply_from_notification((select key from reply), pg_temp.m(20), 'From the lock screen') $$, 'the key allows an answer');
select lives_ok($$ select reply_from_notification((select key from reply), pg_temp.m(20), 'From the lock screen') $$, 'and sending it again');
select pg_temp.act_as_owner();
select results_eq($$ select sender_id, content from messages where id = pg_temp.m(20) $$, $$ values (pg_temp.bilal(), 'From the lock screen') $$, 'the answer comes from him, once');
select is_empty($$ select 1 from get_push_messages(pg_temp.m(13)) $$, 'answering reads the message');
update private.push_reply_keys set expires_at = now() - interval '1 second';
select set_config('role', 'anon', true);
select throws_ok($$ select reply_from_notification((select key from reply), pg_temp.m(21), 'Late') $$, 'P0001', 'message_unavailable', 'an old key stops working');
select pg_temp.act_as_owner();
update conversation_members set last_read_seq = 0 where conversation_id = pg_temp.chat('ab') and user_id = pg_temp.bilal();
truncate reply;
insert into reply select reply_key from get_push_messages(pg_temp.m(13));
select pg_temp.act_as(pg_temp.bilal()::text);
select remove_push_token('token-of-bilal-1234567890');
select set_config('request.jwt.claims', '', true), set_config('role', 'anon', true);
select throws_ok($$ select reply_from_notification((select key from reply), pg_temp.m(21), 'Gone') $$, 'P0001', 'message_unavailable', 'signing out ends the keys of that phone');
select pg_temp.act_as(pg_temp.bilal()::text);
select register_push_token('token-of-bilal-1234567890', 'android');
select pg_temp.act_as_owner();
update user_settings set notification_preview = false where user_id = pg_temp.bilal();
select results_eq($$ select body from get_push_messages(pg_temp.m(13)) $$, $$ values ('New message') $$, 'and hides the words on request');
update conversation_members set is_muted = true where conversation_id = pg_temp.chat('ab') and user_id = pg_temp.bilal();
select is_empty($$ select 1 from get_push_messages(pg_temp.m(13)) $$, 'a muted chat stays silent');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_conversation(pg_temp.chat('ab')) ->> 'is_archived', 'false', 'unless he wants it back');
select clear_conversation(pg_temp.chat('ab'));
select is(get_messages(pg_temp.chat('ab')), '[]'::jsonb, 'Bilal cleared his side');
select pg_temp.act_as(pg_temp.asha()::text);
select isnt(get_messages(pg_temp.chat('ab')), '[]'::jsonb, 'Asha keeps hers');

-- Live channels
select pg_temp.act_as_owner();
select is_empty($$ select 1 from realtime.messages where topic like 'inbox:%' and (payload - 'conversation_id') <> '{}'::jsonb $$, 'an inbox signal carries no message');
select is_empty($$ select 1 from realtime.messages where topic = 'inbox:' || pg_temp.chitra() and payload ->> 'conversation_id' = pg_temp.chat('ab')::text $$, 'and strangers get none');
select set_config('realtime.topic', 'typing:' || pg_temp.chat('ab'), true);
select pg_temp.act_as(pg_temp.bilal()::text);
select lives_ok($$ insert into realtime.messages (topic, extension) values ('typing:' || pg_temp.chat('ab'), 'broadcast') $$, 'Bilal can signal typing');
select pg_temp.act_as(pg_temp.chitra()::text);
select throws_ok($$ insert into realtime.messages (topic, extension) values ('typing:' || pg_temp.chat('ab'), 'broadcast') $$, '42501', null, 'a stranger cannot');

-- An answer that overtakes the read signal
select pg_temp.act_as(pg_temp.asha()::text);
select send_message(pg_temp.m(14), pg_temp.chat('ab'), 'text', 'Question');
select pg_temp.act_as(pg_temp.bilal()::text);
select send_message(pg_temp.m(15), pg_temp.chat('ab'), 'text', 'Quick answer');
select pg_temp.act_as(pg_temp.asha()::text);
select cmp_ok((get_conversation(pg_temp.chat('ab')) ->> 'peer_read_seq')::int, '<', 8, 'writing alone does not claim to have read');
select pg_temp.act_as(pg_temp.bilal()::text);
select mark_read(pg_temp.chat('ab'), 8);
select pg_temp.act_as(pg_temp.asha()::text);
select is((get_conversation(pg_temp.chat('ab')) ->> 'peer_read_seq')::int, 8, 'and the read signal still counts afterwards');

-- Limits
select pg_temp.act_as_owner();
insert into messages (id, conversation_id, sender_id, content, seq, version)
  select gen_random_uuid(), pg_temp.chat('ac'), pg_temp.asha(), 'x', 1000 + n, 1000 + n from generate_series(1, 120) n;
select pg_temp.act_as(pg_temp.asha()::text);
select throws_ok($$ select send_message(pg_temp.m(10), pg_temp.chat('ab'), 'text', 'Too fast') $$, 'P0001', 'message_limit', 'there is a limit per minute');

-- Unfriend and block
select remove_friend(pg_temp.bilal());
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_conversation(pg_temp.chat('ab')) ->> 'can_write', 'false', 'after an unfriend the chat is read-only');
select throws_ok($$ select send_message(pg_temp.m(11), pg_temp.chat('ab'), 'text', 'Hi') $$, 'P0001', 'messaging_unavailable', 'no more messages');
select throws_ok($$ select set_reaction(pg_temp.m(4), '👍') $$, 'P0001', 'message_unavailable', 'nothing on a cleared message');
select throws_ok($$ insert into realtime.messages (topic, extension) values ('typing:' || pg_temp.chat('ab'), 'broadcast') $$, '42501', null, 'no more typing');
select pg_temp.act_as(pg_temp.asha()::text);
select block_user(pg_temp.bilal());
select isnt(get_messages(pg_temp.chat('ab')), '[]'::jsonb, 'the history stays readable');
select pg_temp.act_as(pg_temp.bilal()::text);
select is(get_conversation(pg_temp.chat('ab')) -> 'peer', 'null'::jsonb, 'the blocked person no longer sees her profile');

select set_config('request.jwt.claims', '{"role":"anon"}', true), set_config('role', 'anon', true);
select throws_ok($$ select get_conversations() $$, '42501', null, 'signed-out visitors get nothing');
select throws_ok($$ select send_message(pg_temp.m(12), pg_temp.m(12), 'text', 'x') $$, '42501', null, 'and send nothing');

select pg_temp.act_as_owner();
select * from finish();
rollback;
