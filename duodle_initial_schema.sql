-- Duodle / Supabase: initial database migration (16 public tables)
-- Intended for a fresh project, except the previously suggested device_tokens table.
-- Pairing/unpairing, media finalization, storage policies and FCM dispatch are separate migrations.
-- Run once through Supabase CLI migrations or SQL Editor, not both.
begin;

create schema if not exists duodle_private;
revoke all on schema duodle_private from public, anon, authenticated;
grant usage on schema duodle_private to authenticated, service_role;

-- 1. Profiles
create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Pengguna Duodle' check (char_length(display_name) between 1 and 80),
  username text check (username is null or username ~ '^[a-zA-Z0-9_]{3,32}$'),
  avatar_object_key text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index profiles_username_unique on public.profiles (lower(username)) where username is not null;

-- 2. Couples
create table public.couples (
  id uuid primary key default gen_random_uuid(),
  status text not null default 'pending' check (status in ('pending','active','ended')),
  relationship_date date,
  timezone text not null default 'Asia/Jakarta',
  created_at timestamptz not null default now(),
  ended_at timestamptz,
  check ((status = 'ended') = (ended_at is not null))
);

-- 3. Couple members: two slots per room, one current room per user.
-- Pending membership also occupies a user's current room slot.
create table public.couple_members (
  couple_id uuid not null references public.couples(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  slot smallint not null check (slot in (1,2)),
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  primary key (couple_id,user_id),
  unique (couple_id,slot)
);
create unique index couple_members_one_current_room on public.couple_members(user_id) where left_at is null;

-- 4. Pairing invitations. Store a server-keyed digest, never the raw invite code.
create table public.pairing_invites (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  code_digest text not null unique,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '15 minutes'),
  consumed_at timestamptz,
  revoked_at timestamptz,
  foreign key (couple_id,created_by) references public.couple_members(couple_id,user_id) on delete cascade,
  check (expires_at > created_at),
  check (consumed_at is null or revoked_at is null)
);
create index pairing_invites_couple_idx on public.pairing_invites(couple_id,expires_at);

-- Encrypted payload is a transport envelope, not a cryptographic protocol.
-- Store base64 ciphertext and nonce; key envelopes, algorithm and version are
-- determined by the reviewed client encryption implementation. No plaintext keys.
create function duodle_private.valid_envelope(p jsonb) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p) = 'object'
    and jsonb_typeof(p->'ciphertext') = 'string'
    and length(p->>'ciphertext') > 0
    and jsonb_typeof(p->'nonce') = 'string'
    and length(p->>'nonce') > 0, false)
$$;
revoke all on function duodle_private.valid_envelope(jsonb) from public;
grant execute on function duodle_private.valid_envelope(jsonb) to authenticated, service_role;

-- 5. Moods: one record per user per local calendar day.
create table public.moods (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null,
  author_id uuid not null default auth.uid(),
  mood_date date not null,
  encrypted_payload jsonb not null check (duodle_private.valid_envelope(encrypted_payload)),
  visible_to_partner boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (couple_id,author_id) references public.couple_members(couple_id,user_id) on delete cascade,
  unique (couple_id,author_id,mood_date)
);

-- 6. Letters: body and title are encrypted on the device.
create table public.letters (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null,
  author_id uuid not null default auth.uid(),
  encrypted_payload jsonb not null check (duodle_private.valid_envelope(encrypted_payload)),
  created_at timestamptz not null default now(),
  foreign key (couple_id,author_id) references public.couple_members(couple_id,user_id) on delete cascade
);

-- 7. Memories: notes/title/tags encrypted; date retained for timeline sorting.
create table public.memories (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null,
  author_id uuid not null default auth.uid(),
  memory_date date not null,
  encrypted_payload jsonb not null check (duodle_private.valid_envelope(encrypted_payload)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (couple_id,author_id) references public.couple_members(couple_id,user_id) on delete cascade,
  unique (id,couple_id,author_id)
);

-- 9. Media objects (created before memory_media because of FK dependency).
-- Only a trusted backend should reserve/finalize media or change its status.
create table public.media_objects (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  couple_id uuid,
  visibility text not null check (visibility in ('private','shared')),
  bucket_id text not null check (bucket_id in ('duodle-personal','duodle-shared')),
  object_key text not null,
  purpose text not null check (purpose in ('memory','thumbnail','doodle','avatar')),
  byte_size bigint not null check (byte_size between 1 and 2097152),
  status text not null default 'pending' check (status in ('pending','ready','failed')),
  encryption_metadata jsonb not null check (jsonb_typeof(encryption_metadata) = 'object'),
  created_at timestamptz not null default now(),
  unique (bucket_id,object_key),
  unique (id,couple_id,owner_id),
  foreign key (couple_id,owner_id) references public.couple_members(couple_id,user_id) on delete cascade,
  check (
    (visibility = 'private' and couple_id is null and bucket_id = 'duodle-personal'
      and split_part(object_key,'/',1) = owner_id::text)
    or
    (visibility = 'shared' and couple_id is not null and bucket_id = 'duodle-shared'
      and split_part(object_key,'/',1) = couple_id::text
      and split_part(object_key,'/',2) = owner_id::text)
  )
);

-- 8. Memory-media relation: slots 0..9 enforce max 10 photos per memory.
-- Both the memory and the media must have the same couple and author.
create table public.memory_media (
  memory_id uuid not null,
  media_id uuid not null,
  couple_id uuid not null,
  author_id uuid not null default auth.uid(),
  position smallint not null check (position between 0 and 9),
  primary key (memory_id,media_id),
  unique (memory_id,position),
  foreign key (memory_id,couple_id,author_id) references public.memories(id,couple_id,author_id) on delete cascade,
  foreign key (media_id,couple_id,author_id) references public.media_objects(id,couple_id,owner_id) on delete cascade
);

-- 10. Doodles: private doodles have no couple_id; shared doodles must be members' media.
create table public.doodles (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  couple_id uuid,
  visibility text not null check (visibility in ('private','shared')),
  media_id uuid not null references public.media_objects(id) on delete cascade,
  encrypted_payload jsonb check (encrypted_payload is null or duodle_private.valid_envelope(encrypted_payload)),
  created_at timestamptz not null default now(),
  foreign key (couple_id,author_id) references public.couple_members(couple_id,user_id) on delete cascade,
  check ((visibility = 'private' and couple_id is null) or (visibility = 'shared' and couple_id is not null))
);

-- 11. Calendar events: title/note encrypted; date/time visible for scheduling.
create table public.calendar_events (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null,
  author_id uuid not null default auth.uid(),
  starts_at timestamptz not null,
  ends_at timestamptz,
  all_day boolean not null default false,
  encrypted_payload jsonb not null check (duodle_private.valid_envelope(encrypted_payload)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (couple_id,author_id) references public.couple_members(couple_id,user_id) on delete cascade,
  check (ends_at is null or ends_at >= starts_at)
);

-- 12. Bucket list: either active member can change completion; only author edits text/deletes.
create table public.bucket_items (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null,
  author_id uuid not null default auth.uid(),
  encrypted_payload jsonb not null check (duodle_private.valid_envelope(encrypted_payload)),
  is_completed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (couple_id,author_id) references public.couple_members(couple_id,user_id) on delete cascade
);

-- 13. Device tokens: compatible with the earlier starter SQL.
create table if not exists public.device_tokens (
  token text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null default 'android',
  updated_at timestamptz not null default now()
);
-- Remove only the starter policies we previously supplied. Abort for unknown
-- policies rather than inadvertently leaving a permissive rule in effect.
drop policy if exists "Users manage own device tokens" on public.device_tokens;
drop policy if exists "Read own tokens" on public.device_tokens;
drop policy if exists "Insert own tokens" on public.device_tokens;
drop policy if exists "Update own tokens" on public.device_tokens;
drop policy if exists "Delete own tokens" on public.device_tokens;
do $$ begin
  if exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'device_tokens') then
    raise exception 'Existing custom device_tokens policies: review before applying migration';
  end if;
end $$;

-- 14. Device identity public keys only; immutable after registration except revocation.
create table public.device_keys (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  device_id uuid not null,
  encryption_public_key text not null check (length(encryption_public_key) between 1 and 1024),
  signing_public_key text not null check (length(signing_public_key) between 1 and 1024),
  key_version integer not null default 1 check (key_version > 0),
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  unique (user_id,device_id,key_version)
);

-- 15. Encrypted key backup: never store the recovery secret here.
create table public.encrypted_key_backups (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  backup_version integer not null check (backup_version > 0),
  encrypted_payload jsonb not null check (duodle_private.valid_envelope(encrypted_payload)),
  kdf_metadata jsonb not null check (jsonb_typeof(kdf_metadata) = 'object'),
  created_at timestamptz not null default now(),
  unique (user_id,backup_version)
);

-- 16. Notification preferences (generic push only on baseline).
create table public.notification_preferences (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  category text not null check (category in ('letters','moods','memories','doodles','calendar','bucket_items','shared_canvas')),
  enabled boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (user_id,category)
);

-- Indexes for timeline, membership checks, media and notifications.
create index moods_couple_date_idx on public.moods(couple_id,mood_date desc);
create index letters_couple_created_idx on public.letters(couple_id,created_at desc);
create index memories_couple_date_idx on public.memories(couple_id,memory_date desc);
create index media_objects_owner_idx on public.media_objects(owner_id,status);
create index media_objects_couple_idx on public.media_objects(couple_id,status);
create index memory_media_media_idx on public.memory_media(media_id);
create index doodles_author_created_idx on public.doodles(author_id,created_at desc);
create index doodles_couple_created_idx on public.doodles(couple_id,created_at desc);
create index calendar_couple_start_idx on public.calendar_events(couple_id,starts_at);
create index bucket_couple_created_idx on public.bucket_items(couple_id,created_at desc);
create index if not exists device_tokens_user_idx on public.device_tokens(user_id);
create index device_keys_user_idx on public.device_keys(user_id,revoked_at);

-- RLS helpers: use only auth.uid(), avoid recursive RLS on couple_members.
-- Definer functions live in a non-exposed schema; no dynamic SQL.
create function duodle_private.is_active_member(room uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.couple_members m join public.couples c on c.id = m.couple_id
    where m.couple_id = room and m.user_id = (select auth.uid())
      and m.left_at is null and c.status = 'active'
  )
$$;
create function duodle_private.is_partner(other_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.couple_members a
    join public.couple_members b on b.couple_id = a.couple_id
    join public.couples c on c.id = a.couple_id
    where a.user_id = (select auth.uid()) and b.user_id = other_user
      and a.user_id <> b.user_id and a.left_at is null and b.left_at is null
      and c.status = 'active'
  )
$$;
revoke all on function duodle_private.is_active_member(uuid) from public;
revoke all on function duodle_private.is_partner(uuid) from public;
grant execute on function duodle_private.is_active_member(uuid) to authenticated;
grant execute on function duodle_private.is_partner(uuid) to authenticated;

-- Enable RLS and reset API privileges, including Supabase default table grants.
-- service_role is deliberately backend-only and bypasses RLS.
do $$ declare t text; begin
  foreach t in array array['profiles','couples','couple_members','pairing_invites','moods','letters','memories','memory_media','media_objects','doodles','calendar_events','bucket_items','device_tokens','device_keys','encrypted_key_backups','notification_preferences'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all privileges on table public.%I from public, anon, authenticated', t);
    execute format('grant all privileges on table public.%I to service_role', t);
  end loop;
end $$;

-- Profiles: auto-create on signup, including Google OAuth; backfill existing users.
create function duodle_private.create_profile() returns trigger
language plpgsql security definer set search_path = '' as $$ begin
  insert into public.profiles(user_id) values(new.id) on conflict (user_id) do nothing;
  return new;
end $$;
revoke all on function duodle_private.create_profile() from public;
create trigger duodle_create_profile after insert on auth.users
for each row execute function duodle_private.create_profile();
insert into public.profiles(user_id) select id from auth.users on conflict (user_id) do nothing;

grant select on public.profiles to authenticated;
grant update(display_name,username,avatar_object_key) on public.profiles to authenticated;
create policy profiles_read on public.profiles for select to authenticated
using (user_id = (select auth.uid()) or duodle_private.is_partner(user_id));
create policy profiles_edit_own on public.profiles for update to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Membership/invitations: no direct client INSERT/UPDATE/DELETE.
-- Implement validated atomic pairing/unpair RPCs before enabling app pairing.
grant select on public.couples, public.couple_members to authenticated;
create policy couples_read on public.couples for select to authenticated using (
  duodle_private.is_active_member(id) or (status = 'pending' and exists (
    select 1 from public.couple_members m where m.couple_id = couples.id
    and m.user_id = (select auth.uid()) and m.left_at is null
  ))
);
create policy members_read on public.couple_members for select to authenticated
using (user_id = (select auth.uid()) or duodle_private.is_active_member(couple_id));
-- pairing_invites: RLS enabled, no authenticated privileges or policies.

-- Common author-owned content (only active members can read/write).
-- No UPDATE grants for immutable IDs, author_id or couple_id.
do $$ declare t text; begin
  foreach t in array array['moods','letters','memories','calendar_events','bucket_items'] loop
    execute format('grant select, insert, delete on table public.%I to authenticated', t);
    execute format('create policy insert_own on public.%I for insert to authenticated with check (author_id = (select auth.uid()) and duodle_private.is_active_member(couple_id))', t);
    execute format('create policy delete_own on public.%I for delete to authenticated using (author_id = (select auth.uid()) and duodle_private.is_active_member(couple_id))', t);
  end loop;
  foreach t in array array['letters','memories','calendar_events','bucket_items'] loop
    execute format('create policy read_room on public.%I for select to authenticated using (duodle_private.is_active_member(couple_id))', t);
  end loop;
  foreach t in array array['moods','memories','calendar_events','bucket_items'] loop
    execute format('create policy update_own on public.%I for update to authenticated using (author_id = (select auth.uid()) and duodle_private.is_active_member(couple_id)) with check (author_id = (select auth.uid()) and duodle_private.is_active_member(couple_id))', t);
  end loop;
end $$;
create policy moods_read on public.moods for select to authenticated
using (duodle_private.is_active_member(couple_id) and (author_id = (select auth.uid()) or visible_to_partner));
grant update(encrypted_payload,visible_to_partner) on public.moods to authenticated;
grant update(memory_date,encrypted_payload) on public.memories to authenticated;
grant update(starts_at,ends_at,all_day,encrypted_payload) on public.calendar_events to authenticated;
grant update(encrypted_payload,is_completed) on public.bucket_items to authenticated;
-- Either member can complete an item via an RPC that changes only is_completed.
-- Direct UPDATE remains author-only (avoids allowing partner to rewrite encrypted text).
create function public.set_bucket_item_completed(p_item_id uuid, p_completed boolean)
returns boolean language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or p_completed is null then raise exception 'Not authorized or invalid input'; end if;
  update public.bucket_items b set is_completed = p_completed, updated_at = now()
  where b.id = p_item_id and duodle_private.is_active_member(b.couple_id);
  if not found then raise exception 'Item unavailable'; end if;
  return true;
end $$;
revoke all on function public.set_bucket_item_completed(uuid,boolean) from public, anon, authenticated;
grant execute on function public.set_bucket_item_completed(uuid,boolean) to authenticated;

-- Media metadata: owner can read own pending/private; active members read ready shared only.
grant select on public.media_objects to authenticated;
create policy media_read on public.media_objects for select to authenticated using (
  (visibility = 'private' and owner_id = (select auth.uid())) or
  (visibility = 'shared' and duodle_private.is_active_member(couple_id)
    and (status = 'ready' or owner_id = (select auth.uid())))
);
-- No direct client writes to media_objects until reservation/finalization RPC exists.

grant select, insert, delete on public.memory_media to authenticated;
create policy memory_media_read on public.memory_media for select to authenticated
using (duodle_private.is_active_member(couple_id));
create policy memory_media_attach on public.memory_media for insert to authenticated with check (
  author_id = (select auth.uid()) and duodle_private.is_active_member(couple_id)
  and exists (select 1 from public.media_objects o where o.id = media_id
    and o.owner_id = (select auth.uid()) and o.visibility = 'shared'
    and o.status = 'ready' and o.purpose = 'memory')
);
create policy memory_media_detach on public.memory_media for delete to authenticated
using (author_id = (select auth.uid()) and duodle_private.is_active_member(couple_id));

-- Private and shared doodles use separate visibility scopes; match the referenced media.
grant select, insert, delete on public.doodles to authenticated;
create policy doodles_read on public.doodles for select to authenticated using (
  (visibility = 'private' and author_id = (select auth.uid())) or
  (visibility = 'shared' and duodle_private.is_active_member(couple_id))
);
create policy doodles_insert on public.doodles for insert to authenticated with check (
  author_id = (select auth.uid()) and (visibility = 'private' or duodle_private.is_active_member(couple_id))
  and exists (select 1 from public.media_objects o where o.id = media_id
    and o.owner_id = (select auth.uid()) and o.visibility = doodles.visibility
    and o.couple_id is not distinct from doodles.couple_id
    and o.status = 'ready' and o.purpose = 'doodle')
);
create policy doodles_delete on public.doodles for delete to authenticated using (
  author_id = (select auth.uid()) and (visibility = 'private' or duodle_private.is_active_member(couple_id))
);

-- Device token: user can manage only own registration; release old tokens on logout.
grant select, insert, delete on public.device_tokens to authenticated;
grant update(platform,updated_at,user_id,token) on public.device_tokens to authenticated;
create policy device_tokens_own on public.device_tokens for all to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Public key directory: own or current partner; private keys never belong here.
grant select, insert on public.device_keys to authenticated;
grant update(revoked_at) on public.device_keys to authenticated;
create policy device_keys_read on public.device_keys for select to authenticated
using (user_id = (select auth.uid()) or duodle_private.is_partner(user_id));
create policy device_keys_insert on public.device_keys for insert to authenticated
with check (user_id = (select auth.uid()) and revoked_at is null);
create policy device_keys_revoke on public.device_keys for update to authenticated
using (user_id = (select auth.uid()) and revoked_at is null)
with check (user_id = (select auth.uid()) and revoked_at is not null);

grant select, insert, delete on public.encrypted_key_backups to authenticated;
create policy backups_own on public.encrypted_key_backups for all to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

grant select, insert, delete on public.notification_preferences to authenticated;
grant update(enabled,updated_at,user_id,category) on public.notification_preferences to authenticated;
create policy notification_preferences_own on public.notification_preferences for all to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Server-side updated_at for mutable content.
create function duodle_private.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$ begin new.updated_at := now(); return new; end $$;
revoke all on function duodle_private.touch_updated_at() from public;
do $$ declare t text; begin
  foreach t in array array['profiles','moods','memories','calendar_events','bucket_items','device_tokens','notification_preferences'] loop
    execute format('create trigger duodle_touch_updated_at before update on public.%I for each row execute function duodle_private.touch_updated_at()', t);
  end loop;
end $$;
commit;
