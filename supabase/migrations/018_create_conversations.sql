-- One-to-one conversations. The app never touches these tables: there are no
-- grants and no policies, so every read and write goes through the functions in
-- the next migrations.
alter table public.user_settings
  -- Archived chats stay archived when a message arrives.
  add column keep_archived boolean not null default true,
  -- Notifications show the words, not only that someone wrote.
  add column notification_preview boolean not null default true;
grant update (keep_archived, notification_preview)
  on public.user_settings to authenticated;

create table public.conversations (
  id               uuid primary key default gen_random_uuid(),
  type             text not null default 'direct' check (type = 'direct'),
  -- Ordered, so that the unique constraint allows one conversation per pair.
  user_one_id      uuid not null references public.profiles (id) on delete cascade,
  user_two_id      uuid not null references public.profiles (id) on delete cascade,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  last_message_id  uuid,
  last_message_at  timestamptz,
  last_message_seq bigint not null default 0,
  -- Grows with every change. A device that was offline asks for what is newer.
  version          bigint not null default 0,
  constraint conversations_ordered check (user_one_id < user_two_id),
  constraint conversations_one_per_pair unique (user_one_id, user_two_id)
);
create index conversations_user_two_idx on public.conversations (user_two_id);

create table public.conversation_members (
  id                 uuid primary key default gen_random_uuid(),
  conversation_id    uuid not null references public.conversations (id) on delete cascade,
  user_id            uuid not null references public.profiles (id) on delete cascade,
  joined_at          timestamptz not null default now(),
  last_read_at       timestamptz,
  is_muted           boolean not null default false,
  is_archived        boolean not null default false,
  is_pinned          boolean not null default false,
  last_read_seq      bigint not null default 0,
  last_delivered_seq bigint not null default 0,
  -- What the other person may know. Stands still while read receipts are off.
  shared_read_seq    bigint not null default 0,
  -- "Clear chat" hides everything up to here, for this person only.
  cleared_seq        bigint not null default 0,
  constraint conversation_members_once unique (conversation_id, user_id)
);
create index conversation_members_user_idx on public.conversation_members (user_id);

create table public.messages (
  -- Made by the app, so sending again after a lost answer changes nothing.
  id                        uuid primary key,
  conversation_id           uuid not null references public.conversations (id) on delete cascade,
  sender_id                 uuid not null references public.profiles (id) on delete cascade,
  message_type              text not null default 'text',
  content                   text,
  reply_to_message_id       uuid references public.messages (id) on delete set null,
  forwarded_from_message_id uuid references public.messages (id) on delete set null,
  is_forwarded              boolean not null default false,
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  edited_at                 timestamptz,
  deleted_for_everyone_at   timestamptz,
  seq                       bigint not null,
  version                   bigint not null,
  constraint messages_type_valid check (
    message_type in ('text', 'image', 'video', 'document', 'audio', 'system')),
  constraint messages_content_length check (char_length(content) <= 4000),
  constraint messages_text_not_empty check (
    message_type <> 'text' or deleted_for_everyone_at is not null
    or (content is not null and btrim(content) <> '')),
  constraint messages_deleted_is_empty check (
    deleted_for_everyone_at is null or content is null),
  constraint messages_seq_once unique (conversation_id, seq)
);
create index messages_version_idx on public.messages (conversation_id, version);
create index messages_sender_time_idx on public.messages (sender_id, created_at);
create index messages_reply_idx on public.messages (reply_to_message_id)
  where reply_to_message_id is not null;
create index messages_forwarded_idx on public.messages (forwarded_from_message_id)
  where forwarded_from_message_id is not null;
create index messages_content_trgm_idx on public.messages
  using gin (lower(content) extensions.gin_trgm_ops);

alter table public.conversations
  add constraint conversations_last_message_fk
  foreign key (last_message_id) references public.messages (id) on delete set null;
create index conversations_last_message_idx on public.conversations (last_message_id);

create table public.message_receipts (
  id           uuid primary key default gen_random_uuid(),
  message_id   uuid not null references public.messages (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  delivered_at timestamptz not null default now(),
  -- Stays empty when the reader has read receipts off.
  read_at      timestamptz,
  constraint message_receipts_once unique (message_id, user_id)
);
create index message_receipts_user_idx on public.message_receipts (user_id);

create table public.message_deletions (
  id            uuid primary key default gen_random_uuid(),
  message_id    uuid not null references public.messages (id) on delete cascade,
  user_id       uuid not null references public.profiles (id) on delete cascade,
  deleted_at    timestamptz not null default now(),
  deletion_type text not null check (deletion_type in ('for_me', 'for_everyone')),
  constraint message_deletions_once unique (message_id, user_id, deletion_type)
);
create index message_deletions_user_idx on public.message_deletions (user_id, message_id);

create table public.message_reactions (
  id         uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.messages (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  emoji      text not null check (char_length(emoji) between 1 and 16
                                  and emoji !~ '[[:alnum:][:space:]<>]'),
  created_at timestamptz not null default now(),
  -- One reaction per person. Another emoji replaces it.
  constraint message_reactions_once unique (message_id, user_id)
);
create index message_reactions_user_idx on public.message_reactions (user_id);

-- The file behind a message. Forwarding points at the same file.
create table public.message_media (
  message_id  uuid primary key references public.messages (id) on delete cascade,
  path        text not null,
  mime_type   text not null,
  size_bytes  bigint not null check (size_bytes > 0),
  file_name   text not null check (char_length(file_name) between 1 and 200),
  width       int check (width between 1 and 20000),
  height      int check (height between 1 and 20000),
  duration_ms int check (duration_ms between 0 and 86400000),
  waveform    smallint[] check (cardinality(waveform) <= 100)
);
create index message_media_path_idx on public.message_media (path);

alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_receipts enable row level security;
alter table public.message_deletions enable row level security;
alter table public.message_reactions enable row level security;
alter table public.message_media enable row level security;

revoke all on
  public.conversations, public.conversation_members, public.messages,
  public.message_receipts, public.message_deletions, public.message_reactions,
  public.message_media
from public, anon, authenticated;
grant select, insert, update, delete on
  public.conversations, public.conversation_members, public.messages,
  public.message_receipts, public.message_deletions, public.message_reactions,
  public.message_media
to service_role;
