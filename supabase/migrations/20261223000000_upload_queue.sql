begin;
-- Retire the policies installed by media_functions and delete_functions.
-- The restrictive B2 policy still blocks all three Duodle bucket names.
drop policy if exists personal_select on storage.objects;
drop policy if exists personal_insert on storage.objects;
drop policy if exists shared_select on storage.objects;
drop policy if exists shared_insert on storage.objects;
drop policy if exists duodle_account_not_deleting on storage.objects;
drop policy if exists duodle_upload_delete_guard on storage.objects;
drop function if exists duodle_private.can_upload_during_deletion(text,text);

-- Apply the same grants to metadata, envelopes and gateway reads.
alter policy media_read on public.media_objects using (
  (owner_id = (select auth.uid()) and status='pending' and duodle_private.is_active_member(couple_id))
  or duodle_private.can_read_media(id)
);
create policy account_not_deleting on public.room_public_keys as restrictive for all to authenticated
  using ((select duodle_private.account_available())) with check ((select duodle_private.account_available()));
create policy account_not_deleting on public.room_identity_backups as restrictive for all to authenticated
  using ((select duodle_private.account_available())) with check ((select duodle_private.account_available()));

-- Exact byte reservation: every row (pending/ready/failed) counts until verified delete.
-- 8 GB soft app cap; B2 physical storage is still separately capped/monitored.
create or replace function duodle_private.reserve_media(
 p_media_id uuid,p_visibility text,p_purpose text,p_byte_size bigint,
 p_encryption_metadata jsonb,p_couple_id uuid default null
) returns jsonb language plpgsql security definer set search_path='' as $f$
declare u uuid:=auth.uid(); k text; existing public.media_objects%rowtype; used_bytes numeric;
begin
  if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
  -- Only the shared memory path has a gateway and a pair of room envelopes.
  if p_visibility is distinct from 'shared' or p_purpose is distinct from 'memory' or p_couple_id is null then
    return jsonb_build_object('ok',false,'error','INVALID_SCOPE');
  end if;
  if p_media_id is null or p_byte_size is null or p_byte_size not between 5 and 50000000
     or jsonb_typeof(p_encryption_metadata) is distinct from 'object'
     or p_encryption_metadata->>'format' is distinct from 'KPGF1'
     or jsonb_typeof(p_encryption_metadata->'sha256') is distinct from 'string'
     or p_encryption_metadata->>'sha256' !~ '^[0-9a-f]{64}$'
     or p_encryption_metadata - 'format' - 'sha256' <> '{}'::jsonb then
    return jsonb_build_object('ok',false,'error','INVALID_MEDIA');
  end if;
  perform pg_advisory_xact_lock(712603,3);
  perform pg_advisory_xact_lock(712603,2);
  if exists(select 1 from duodle_private.media_deletions where media_id=p_media_id) then
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  if not duodle_private.is_active_member(p_couple_id) then
    return jsonb_build_object('ok',false,'error','ROOM_UNAVAILABLE');
  end if;
  k:=u::text||'/'||p_media_id::text||'.enc';
  select * into existing from public.media_objects where id=p_media_id;
  if found then
    if existing.owner_id<>u or existing.bucket_id<>'duodle-media' or existing.object_key<>k
       or existing.couple_id is distinct from p_couple_id or existing.visibility<>p_visibility
       or existing.purpose<>p_purpose or existing.byte_size<>p_byte_size
       or existing.encryption_metadata<>p_encryption_metadata or existing.status='failed' then
      return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
    end if;
    return jsonb_build_object('ok',true,'media_id',existing.id,'bucket_id','duodle-media','object_key',k,'status',existing.status);
  end if;
  select coalesce(sum(byte_size),0) into used_bytes from public.media_objects;
  if used_bytes+p_byte_size>8000000000 then return jsonb_build_object('ok',false,'error','STORAGE_QUOTA_EXCEEDED'); end if;
  insert into public.media_objects(id,owner_id,couple_id,visibility,bucket_id,object_key,purpose,byte_size,encryption_metadata)
  values(p_media_id,u,p_couple_id,p_visibility,'duodle-media',k,p_purpose,p_byte_size,p_encryption_metadata);
  return jsonb_build_object('ok',true,'media_id',p_media_id,'bucket_id','duodle-media','object_key',k,'status','pending');
end $f$;

-- Existing public.finalize_media wrapper is retained; no client-supplied receipt.
create or replace function duodle_private.finalize_media(p_media_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare u uuid:=auth.uid(); m public.media_objects%rowtype;
begin
  perform pg_advisory_xact_lock(712603,3);
  if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
  select * into m from public.media_objects where id=p_media_id and owner_id=u for update;
  if not found or m.status not in ('pending','ready') or m.b2_file_id is null
     or m.b2_verified_at is null or m.b2_deleted_at is not null
     or exists(select 1 from duodle_private.media_deletions where media_id=p_media_id) then
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  if m.status='ready' then
    return jsonb_build_object('ok',true,'media_id',m.id,'bucket_id',m.bucket_id,'object_key',m.object_key,'status','ready');
  end if;
  if m.visibility='shared' and not duodle_private.is_active_member(m.couple_id) then
    return jsonb_build_object('ok',false,'error','ROOM_UNAVAILABLE');
  end if;
  if not exists(select 1 from public.media_key_envelopes e join public.room_public_keys k on k.user_id=e.recipient_id and k.couple_id=m.couple_id
   where e.media_id=m.id and e.payload_generation=m.payload_generation and k.user_id=u and substring(e.envelope from 6 for 32)=sha256(decode(k.public_key,'base64'))) then
    return jsonb_build_object('ok',false,'error','OWNER_ENVELOPE_REQUIRED');
  end if;
  if m.visibility='shared' and not exists(select 1 from public.media_key_envelopes e join public.room_public_keys k on k.user_id=e.recipient_id and k.couple_id=m.couple_id
    join public.couple_members b on b.user_id=k.user_id and b.couple_id=m.couple_id and b.left_at is null
    where e.media_id=m.id and e.payload_generation=m.payload_generation and k.user_id<>u and substring(e.envelope from 6 for 32)=sha256(decode(k.public_key,'base64'))
      and not exists(select 1 from duodle_private.account_deletions where user_id=k.user_id)) then
    return jsonb_build_object('ok',false,'error','PARTNER_ENVELOPE_REQUIRED');
  end if;
  update public.media_objects set status='ready' where id=m.id;
  if m.visibility='shared' then
    insert into public.media_access_grants(media_id,granted_to,pairing_id)
      select m.id,b.user_id,m.couple_id from public.couple_members b
        where b.couple_id=m.couple_id and b.user_id<>u and b.left_at is null
      on conflict do nothing;
  end if;
  return jsonb_build_object('ok',true,'media_id',m.id,'bucket_id',m.bucket_id,'object_key',m.object_key,'status','ready');
end $f$;

grant execute on function public.reserve_media(uuid,text,text,bigint,jsonb,uuid),
  public.finalize_media(uuid) to authenticated;

-- Store only the wrapped keys. Retrying a rewrap creates fresh randomness.
create function public.attach_memory_envelopes(p_media_id uuid,p_partner uuid,
  p_owner_envelope text,p_partner_envelope text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare m public.media_objects%rowtype; u uuid:=auth.uid(); recipient uuid; wrapped bytea;
begin
  perform pg_advisory_xact_lock(712603,3);
  select * into m from public.media_objects where id=p_media_id and owner_id=u
    and purpose='memory' and visibility='shared' and status='pending' for update;
  if not found or not duodle_private.account_available() or not duodle_private.is_active_member(m.couple_id)
    or p_partner is null or p_partner=u or not exists(select from public.couple_members b
      where b.user_id=p_partner and b.couple_id=m.couple_id and b.left_at is null)
    or exists(select from duodle_private.account_deletions where user_id=p_partner)
    or length(p_owner_envelope)<>1640 or length(p_partner_envelope)<>1640 then
    return jsonb_build_object('ok',false,'error','INVALID_RECIPIENT');
  end if;
  foreach recipient in array array[u,p_partner] loop
    wrapped:=decode(case when recipient=u then p_owner_envelope else p_partner_envelope end,'base64');
    if not exists(select from public.room_public_keys k where k.couple_id=m.couple_id and k.user_id=recipient
        and sha256(decode(k.public_key,'base64'))=substring(wrapped from 6 for 32)) then
      raise exception 'FINGERPRINT_MISMATCH';
    end if;
    insert into public.media_key_envelopes(media_id,payload_generation,recipient_id,envelope)
      values(m.id,m.payload_generation,recipient,wrapped) on conflict do nothing;
  end loop;
  return jsonb_build_object('ok',true);
end $$;
revoke all on function public.attach_memory_envelopes(uuid,uuid,text,text) from public,anon;
grant execute on function public.attach_memory_envelopes(uuid,uuid,text,text) to authenticated;

-- Service only. Acquire a short lease for reconciliation after an interrupted request.
create function public.b2_upload_lease(p_media_id uuid,p_actor uuid,p_size bigint,p_sha1 text,p_sha256 text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare m public.media_objects%rowtype; result jsonb;
begin
  perform pg_advisory_xact_lock(712603,3);
  select * into m from public.media_objects where id=p_media_id and owner_id=p_actor
    and status in ('pending','ready') and purpose='memory' and visibility='shared' for update;
  if not found or m.byte_size is distinct from p_size
    or m.encryption_metadata->>'sha256' is distinct from p_sha256 or p_sha256 is null
    or exists(select from duodle_private.account_deletions where user_id=p_actor)
    or exists(select from duodle_private.media_deletions where media_id=m.id)
    or not exists(select from public.couple_members b join public.couples c on c.id=b.couple_id
      where b.user_id=p_actor and b.couple_id=m.couple_id and b.left_at is null and c.status='active')
    or (select count(*) from public.media_key_envelopes e
        join public.couple_members b on b.couple_id=m.couple_id and b.user_id=e.recipient_id and b.left_at is null
        where e.media_id=m.id and e.payload_generation=m.payload_generation
          and not exists(select from duodle_private.account_deletions d where d.user_id=e.recipient_id))<>2 then
    return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
  end if;
  result:=public.b2_claim_upload(p_media_id,p_actor,p_size,p_sha1);
  if result->>'ok'='true' then return result; end if;
  if m.b2_sha1 is distinct from p_sha1 or m.b2_upload_started_at is null then return result; end if;
  if m.b2_verified_at is not null and m.b2_file_id is not null and m.b2_deleted_at is null then
    return jsonb_build_object('ok',true,'recorded',true);
  end if;
  if m.status<>'pending' or m.b2_upload_started_at>clock_timestamp()-interval '5 minutes' then return result; end if;
  update public.media_objects set b2_upload_started_at=clock_timestamp() where id=m.id;
  return jsonb_build_object('ok',true,'reconcile',true,'object_key',m.object_key);
end $$;
revoke all on function public.b2_upload_lease(uuid,uuid,bigint,text,text) from public,anon,authenticated;
grant execute on function public.b2_upload_lease(uuid,uuid,bigint,text,text) to service_role;

-- Legacy Edge Functions cannot remove B2 versions. Stop before ending a room
-- or hiding a ready object. B2 workers use b2_begin_delete/b2_confirm_delete.
create or replace function public.begin_media_deletion(p_user_id uuid,p_media_id uuid)
returns jsonb language sql set search_path='' as $$
  select jsonb_build_object('ok',false,'error','B2_DELETE_REQUIRED')
$$;
alter function public.begin_account_deletion(uuid,uuid) set schema duodle_private;
revoke all on function duodle_private.begin_account_deletion(uuid,uuid) from public,anon,authenticated,service_role;
create function public.begin_account_deletion(p_user_id uuid,p_session_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
  perform pg_advisory_xact_lock(712603,3);
  if exists(select from public.media_objects where owner_id=p_user_id) then
    return jsonb_build_object('ok',false,'error','B2_DELETE_REQUIRED');
  end if;
  return duodle_private.begin_account_deletion(p_user_id,p_session_id);
end $$;
revoke all on function public.begin_account_deletion(uuid,uuid) from public,anon,authenticated;
grant execute on function public.begin_account_deletion(uuid,uuid) to service_role;
commit;
