-- Requires 20261215090000_e2ee_revision.sql and its prerequisites.
-- Empty media database only. Pause clients/old delete functions before applying.
begin;
select pg_advisory_xact_lock(712603,3);
select pg_advisory_xact_lock(712603,2);
do $guard$ begin
  if exists(select 1 from public.media_objects) or exists(select 1 from storage.objects where bucket_id in ('duodle-personal','duodle-shared','duodle-media')) then
    raise exception 'Media not empty: migrate ciphertext/version IDs separately';
  end if;
  if not exists(select 1 from pg_constraint where conrelid='public.media_objects'::regclass and conname='media_single_bucket')
     or to_regprocedure('duodle_private.can_read_media(uuid)') is null then
    raise exception 'Apply the existing Duodle E2EE revision first';
  end if;
end $guard$;

-- Preserve owner_id/media_id.enc path and bucket ID from E2EE revision.
alter table public.media_objects drop constraint media_objects_byte_size_check,
  add constraint media_objects_byte_size_check check (byte_size between 1 and 50000000),
  add column b2_upload_started_at timestamptz,
  add column b2_sha1 text check (b2_sha1 ~ '^[0-9a-f]{40}$'),
  add column b2_file_id text unique,
  add column b2_verified_at timestamptz,
  add column b2_deleted_at timestamptz;

-- Deny ALL direct Duodle storage access even if another permissive policy remains.
drop policy if exists duodle_media_select on storage.objects;
drop policy if exists duodle_media_insert on storage.objects;
create policy duodle_b2_no_supabase_storage on storage.objects
as restrictive for all to anon,authenticated
using (bucket_id not in ('duodle-personal','duodle-shared','duodle-media'))
with check (bucket_id not in ('duodle-personal','duodle-shared','duodle-media'));

-- Keep the old Storage RPCs closed until room keys and queue RPCs are installed.
revoke execute on function public.reserve_media(uuid,text,text,bigint,jsonb,uuid),
  public.finalize_media(uuid) from authenticated;

-- Cheap authenticated preflight; service-only claim repeats all checks.
create function public.b2_upload_target(p_media_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $f$
declare m public.media_objects%rowtype;
begin
  if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
  select * into m from public.media_objects where id=p_media_id and owner_id=auth.uid() and status='pending'
    and not exists(select 1 from duodle_private.media_deletions where media_id=p_media_id);
  if not found or (m.visibility='shared' and not duodle_private.is_active_member(m.couple_id)) then
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  if m.b2_upload_started_at is not null then return jsonb_build_object('ok',false,'error','UPLOAD_ALREADY_CLAIMED'); end if;
  return jsonb_build_object('ok',true,'bucket_id',m.bucket_id,'object_key',m.object_key,'byte_size',m.byte_size);
end $f$;

-- Gateway only: actor must come from validated /auth/v1/user, never client JSON.
create function public.b2_claim_upload(p_media_id uuid,p_actor uuid,p_size bigint,p_sha1 text)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare m public.media_objects%rowtype;
begin
  perform pg_advisory_xact_lock(712603,3);
  select * into m from public.media_objects where id=p_media_id and owner_id=p_actor for update;
  if not found or m.status<>'pending' or m.bucket_id<>'duodle-media'
     or exists(select 1 from duodle_private.account_deletions where user_id=p_actor)
     or exists(select 1 from duodle_private.media_deletions where media_id=p_media_id)
     or (m.visibility='shared' and not exists(select 1 from public.couple_members cm join public.couples c on c.id=cm.couple_id
          where cm.couple_id=m.couple_id and cm.user_id=p_actor and cm.left_at is null and c.status='active')) then
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  if p_size is distinct from m.byte_size or p_sha1 is null or p_sha1 !~ '^[0-9a-f]{40}$' then
    return jsonb_build_object('ok',false,'error','SIZE_OR_HASH_MISMATCH');
  end if;
  if m.b2_upload_started_at is not null then
    return jsonb_build_object('ok',false,'error','UPLOAD_ALREADY_CLAIMED');
  end if;
  update public.media_objects set b2_upload_started_at=clock_timestamp(), b2_sha1=p_sha1 where id=m.id;
  return jsonb_build_object('ok',true,'bucket_id',m.bucket_id,'object_key',m.object_key,'byte_size',m.byte_size);
end $f$;

-- Persist trusted B2 upload receipt even if unpair/account deletion happened during upload.
-- Never turns pending into ready here.
create function public.b2_record_upload(p_media_id uuid,p_actor uuid,p_file_id text,p_size bigint,p_sha1 text)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare m public.media_objects%rowtype;
begin
  perform pg_advisory_xact_lock(712603,3);
  select * into m from public.media_objects where id=p_media_id and owner_id=p_actor for update;
  if not found or m.b2_upload_started_at is null or m.b2_deleted_at is not null
    or p_file_id is null or length(p_file_id) not between 1 and 1024
    or p_size is distinct from m.byte_size or p_sha1 is distinct from m.b2_sha1
    or (m.b2_file_id is not null and m.b2_file_id<>p_file_id) then
    return jsonb_build_object('ok',false,'error','UPLOAD_RECEIPT_CONFLICT');
  end if;
  update public.media_objects set b2_file_id=p_file_id,b2_verified_at=coalesce(b2_verified_at,clock_timestamp()) where id=m.id;
  return jsonb_build_object('ok',true);
end $f$;

-- User-scoped authorization honors original E2EE grant/revocation rules.
create function public.b2_read_media(p_media_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $f$
declare m public.media_objects%rowtype;
begin
  if not duodle_private.can_read_media(p_media_id) then return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
  select * into m from public.media_objects where id=p_media_id and status='ready'
    and b2_file_id is not null and b2_verified_at is not null and b2_deleted_at is null
    and not exists(select 1 from duodle_private.media_deletions where media_id=p_media_id);
  if not found then return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
  return jsonb_build_object('ok',true,'bucket_id',m.bucket_id,'file_id',m.b2_file_id,'byte_size',m.byte_size,'sha1',m.b2_sha1);
end $f$;

-- Block legacy Storage/account cleanup from losing the only B2 locator.
create function duodle_private.b2_require_delete_receipt() returns trigger
language plpgsql security definer set search_path='' as $f$
begin
  if old.b2_upload_started_at is not null and old.b2_deleted_at is null then
    raise exception 'B2_DELETE_RECEIPT_REQUIRED';
  end if;
  return old;
end $f$;
create trigger duodle_b2_delete_guard before delete on public.media_objects
for each row execute function duodle_private.b2_require_delete_receipt();

create function public.b2_begin_delete(p_media_id uuid,p_actor uuid) returns jsonb
language plpgsql security definer set search_path='' as $f$
declare m public.media_objects%rowtype;
begin
  perform pg_advisory_xact_lock(712603,3);
  select * into m from public.media_objects where id=p_media_id and owner_id=p_actor for update;
  if not found then
    if exists(select 1 from duodle_private.media_deletions where media_id=p_media_id and owner_id=p_actor) then
      return jsonb_build_object('ok',true,'already_deleted',true);
    end if;
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  if m.b2_upload_started_at is not null and m.b2_file_id is null and m.b2_deleted_at is null then
    return jsonb_build_object('ok',false,'error','UPLOAD_RECONCILIATION_REQUIRED');
  end if;
  insert into duodle_private.media_deletions(media_id,owner_id) values(m.id,p_actor) on conflict do nothing;
  update public.media_objects set status='failed' where id=m.id;
  return jsonb_build_object('ok',true,'bucket_id',m.bucket_id,'object_key',m.object_key,'file_id',m.b2_file_id);
end $f$;

-- Gateway only, after B2 confirms version deleted (or exact version already absent).
create function public.b2_confirm_delete(p_media_id uuid,p_actor uuid,p_file_id text) returns jsonb
language plpgsql security definer set search_path='' as $f$
declare m public.media_objects%rowtype; result jsonb;
begin
  perform pg_advisory_xact_lock(712603,3);
  if not exists(select 1 from duodle_private.media_deletions where media_id=p_media_id and owner_id=p_actor) then
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  select * into m from public.media_objects where id=p_media_id and owner_id=p_actor for update;
  if not found then return jsonb_build_object('ok',true,'already_deleted',true); end if;
  if m.status<>'failed' or p_file_id is distinct from m.b2_file_id or
     (m.b2_upload_started_at is not null and m.b2_file_id is null) then
    return jsonb_build_object('ok',false,'error','UPLOAD_RECONCILIATION_REQUIRED');
  end if;
  update public.media_objects set b2_deleted_at=clock_timestamp() where id=m.id;
  result:=public.finish_media_deletion(p_actor,p_media_id);
  if result->>'ok' is distinct from 'true' then raise exception 'DELETE_FINALIZATION_FAILED'; end if;
  return result;
end $f$;

revoke all on function public.b2_claim_upload(uuid,uuid,bigint,text),public.b2_record_upload(uuid,uuid,text,bigint,text),
  public.b2_begin_delete(uuid,uuid),public.b2_confirm_delete(uuid,uuid,text)
  from public,anon,authenticated;
grant execute on function public.b2_claim_upload(uuid,uuid,bigint,text),public.b2_record_upload(uuid,uuid,text,bigint,text),
  public.b2_begin_delete(uuid,uuid),public.b2_confirm_delete(uuid,uuid,text) to service_role;
revoke all on function public.b2_read_media(uuid),public.b2_upload_target(uuid) from public,anon,authenticated,service_role;
grant execute on function public.b2_read_media(uuid),public.b2_upload_target(uuid) to authenticated;
revoke all on function duodle_private.b2_require_delete_receipt() from public,anon,authenticated,service_role;
commit;
