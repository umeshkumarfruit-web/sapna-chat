-- Run with: supabase test db
-- Asha writes with Bilal and with Chitra. Bilal and Chitra are strangers.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(32);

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
create function pg_temp.dev() returns uuid language sql immutable as $$ select 'dddddddd-0000-4000-8000-000000000004'::uuid $$;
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

create function pg_temp.s(n int) returns uuid language sql immutable as $$ select ('11111111-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create temp table ids (name text primary key, id uuid);
grant select, insert on ids to public;
create function pg_temp.chat() returns uuid language sql stable as $$ select id from ids where name = 'ab' $$;
-- What the current person gets, as "username:number of stories".
create function pg_temp.sees_stories() returns text language sql as $$
  select coalesce(string_agg((g #>> '{user,username}') || ':' || jsonb_array_length(g -> 'stories'), ',' order by g #>> '{user,username}'), '')
  from jsonb_array_elements(public.get_stories()) g $$;
grant execute on all functions in schema pg_temp to public;

-- Sharing
select pg_temp.act_as(pg_temp.asha()::text);
select lives_ok($$ select post_story(pg_temp.s(1), 'Kites', 2) $$, 'Asha shares words');
select lives_ok($$ select post_story(pg_temp.s(1), 'Kites', 2) $$, 'and again after a lost answer');
select throws_ok($$ select post_story(pg_temp.s(2), '  ') $$, 'P0001', 'story_invalid', 'nothing cannot be shared');
select throws_ok($$ select post_story(pg_temp.s(2), '', 0, 'jpg') $$, 'P0001', 'media_invalid', 'nor a photo that is not there');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('stories', pg_temp.bilal() || '/' || pg_temp.s(2) || '.jpg') $$, '42501', null, 'nobody uploads into the folder of someone else');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('stories', pg_temp.asha() || '/' || pg_temp.s(2) || '.jpg') $$, 'a photo is uploaded first');
select lives_ok($$ select post_story(pg_temp.s(2), 'Terrace', 0, 'jpg') $$, 'then shared');
select is(pg_temp.sees_stories(), 'zz_asha_01:2', 'she sees her own stories, once each');
select throws_ok($$ select * from stories $$, '42501', null, 'the table itself is closed');
select throws_ok($$ select * from story_views $$, '42501', null, 'and so is the list of viewers');

-- Watching and liking
select pg_temp.act_as(pg_temp.bilal()::text);
select is(pg_temp.sees_stories(), 'zz_asha_01:2', 'a friend sees them');
select isnt_empty($$ select 1 from storage.objects where bucket_id = 'stories' $$, 'and can open the photo');
select is(get_stories() #>> '{0,stories,0,seen}', 'false', 'not watched yet');
select view_story(pg_temp.s(1));
select like_story(pg_temp.s(1), true);
select view_story(pg_temp.s(1));
select is((get_stories() #> '{0,stories,0}') - 'created_at', jsonb_build_object('id', pg_temp.s(1), 'user_id', pg_temp.asha(), 'content', 'Kites', 'gradient', 2, 'seen', true, 'liked', true), 'watched and liked, and no word about other viewers');
select throws_ok($$ select post_story(pg_temp.s(1), 'Mine now') $$, 'P0001', 'story_invalid', 'he cannot take over her story');
select pg_temp.act_as(pg_temp.dev()::text);
select is(pg_temp.sees_stories(), '', 'a stranger sees nothing');
select throws_ok($$ select view_story(pg_temp.s(1)) $$, 'P0001', 'story_unavailable', 'cannot watch');
select is(get_story(pg_temp.s(1)), null, 'nor open it directly');
select is_empty($$ select 1 from storage.objects where bucket_id = 'stories' $$, 'nor its photo');
select pg_temp.act_as(pg_temp.asha()::text);
select is(get_stories() #>> '{0,stories,0,viewers,0,user,username}', 'zz_bilal', 'Asha learns who watched');
select is(get_stories() #>> '{0,stories,0,viewers,0,liked}', 'true', 'and who liked it');
select throws_ok($$ select like_story(pg_temp.s(1), true) $$, 'P0001', 'story_invalid', 'nobody likes their own story');

-- Answering
select pg_temp.act_as(pg_temp.bilal()::text);
insert into ids select 'ab', (open_conversation(pg_temp.asha()) ->> 'id')::uuid;
select is(reply_to_story(pg_temp.s(101), pg_temp.chat(), pg_temp.s(1), 'So high!') #>> '{story,content}', 'Kites', 'an answer carries its story');
select throws_ok($$ select reply_to_story(pg_temp.s(102), pg_temp.chat(), pg_temp.s(9), 'What?') $$, 'P0001', 'story_unavailable', 'an answer to nothing is not sent');
select pg_temp.act_as_owner();
select is_empty($$ select 1 from messages where id = pg_temp.s(102) $$, 'not even as a plain message');
select is(private.push_words(m), 'Replied to your story: So high!', 'the notification says what it is about') from messages m where id = pg_temp.s(101);

-- After 24 hours
update stories set expires_at = now() - interval '1 second' where id = pg_temp.s(1);
select pg_temp.act_as(pg_temp.bilal()::text);
select is(pg_temp.sees_stories(), 'zz_asha_01:1', 'a story ends');
select is(get_messages(pg_temp.chat()) #> '{0,story}', '{}'::jsonb, 'its answer stays, without the story');
select lives_ok($$ select reply_to_story(pg_temp.s(101), pg_temp.chat(), pg_temp.s(1), 'So high!') $$, 'a repeated answer still counts');
select pg_temp.act_as(pg_temp.asha()::text);
select is(get_messages(pg_temp.chat()) #>> '{0,story,content}', 'Kites', 'Asha still knows which story it was about');
select is(get_story(pg_temp.s(1)) #>> '{stories,0,content}', 'Kites', 'and can open it');
select delete_story(pg_temp.s(1));
select is(get_messages(pg_temp.chat()) #> '{0,story}', '{}'::jsonb, 'until she deletes it');

select * from finish();
rollback;
