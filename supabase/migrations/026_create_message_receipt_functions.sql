-- When a message arrived and when it was read, and "delivered" for phones on
-- which the app is closed.

-- Only the sender may ask. As in the chat list, someone who hides their own
-- read receipts does not see those of others.
create function public.get_message_receipt(message_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  me uuid := private.require_user();
  asked public.messages := private.visible_message(message_id);
begin
  if asked.sender_id <> me then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  return coalesce((
    select jsonb_build_object(
      'delivered_at', r.delivered_at,
      'read_at', case when s.read_receipts_enabled then r.read_at end)
    from public.message_receipts r
    join public.user_settings s on s.user_id = me
    where r.message_id = asked.id and r.user_id <> me
  ), '{}'::jsonb);
end;
$$;

-- A closed app has no session, so it uses the key of the notification that it
-- just received, like reply_from_notification. The key says who received which
-- message, and this can tell the sender no more than that it arrived.
create function public.delivered_from_notification(reply_key text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  allowed private.push_reply_keys;
begin
  select k.* into allowed
  from private.push_reply_keys k
  join public.push_tokens t on t.id = k.push_token_id and t.user_id = k.user_id
  where k.key_hash = sha256(convert_to(delivered_from_notification.reply_key, 'UTF8'))
    and k.expires_at > now();
  if not found then
    raise exception using errcode = 'P0001', message = 'message_unavailable';
  end if;
  -- Until this transaction ends, the caller is the owner of the key.
  perform set_config('request.jwt.claims',
    json_build_object('sub', allowed.user_id, 'role', 'authenticated')::text, true);
  -- As in mark_delivered, a block keeps this from the other person.
  if exists (select 1 from public.conversations c
             where c.id = allowed.conversation_id
               and not private.is_blocked_between(c.user_one_id, c.user_two_id)) then
    perform private.mark_seen(allowed.conversation_id, allowed.message_seq, false);
  end if;
end;
$$;

revoke execute on function public.get_message_receipt(uuid),
  public.delivered_from_notification(text) from public, anon, authenticated;
grant execute on function public.get_message_receipt(uuid) to authenticated;
grant execute on function public.delivered_from_notification(text) to anon, authenticated;
