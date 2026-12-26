-- Apply AFTER initial schema and pairing_functions.sql.
-- Fresh B2 projects have no legacy buckets. Validate any existing legacy pair.
-- This migration replaces ONLY known Duodle policies. Unknown storage policies
-- abort the transaction: permissive policies are OR-combined by PostgreSQL.
begin;
do $$ begin
  if exists(select from storage.buckets where id in ('duodle-personal','duodle-shared'))
    and (select count(*) from storage.buckets where id in ('duodle-personal','duodle-shared')
      and public=false and file_size_limit between 1 and 2097152
      and allowed_mime_types=array['application/octet-stream']::text[])<>2 then
    raise exception 'Configure both Duodle buckets: private, max 2 MiB, MIME application/octet-stream';
  end if;
  -- Establish the initial quota accounting baseline. Storage API, not SQL DELETE,
  -- must clean orphan objects before this migration is applied.
  if exists(select 1 from storage.objects o where o.bucket_id in ('duodle-personal','duodle-shared')
    and not exists(select 1 from public.media_objects m where m.bucket_id=o.bucket_id and m.object_key=o.name)) then
    raise exception 'Untracked Duodle storage objects found; reconcile via Storage API before migration';
  end if;
  if exists(select 1 from public.media_objects m where m.status='ready' and not exists(
    select 1 from storage.objects o where o.bucket_id=m.bucket_id and o.name=m.object_key
      and o.metadata->>'size'=m.byte_size::text)) then
    raise exception 'Existing ready media size/existence mismatch; reconcile before migration';
  end if;
  if exists(select 1 from pg_policies where schemaname='storage' and tablename='objects'
    and policyname not in ('Manage own personal media','personal_select','personal_insert','shared_select','shared_insert')) then
    raise exception 'Unknown storage.objects policy found; review for bypass before applying';
  end if;
end $$;

drop policy if exists "Manage own personal media" on storage.objects;
drop policy if exists personal_select on storage.objects;
drop policy if exists personal_insert on storage.objects;
drop policy if exists shared_select on storage.objects;
drop policy if exists shared_insert on storage.objects;

create policy personal_select on storage.objects for select to authenticated using (
  bucket_id='duodle-personal' and exists(select 1 from public.media_objects m
    where m.bucket_id=storage.objects.bucket_id and m.object_key=storage.objects.name
      and m.owner_id=(select auth.uid()) and m.visibility='private' and m.status='ready')
);
create policy personal_insert on storage.objects for insert to authenticated with check (
  bucket_id='duodle-personal' and (storage.foldername(name))[1]=(select auth.uid())::text
  and exists(select 1 from public.media_objects m where m.bucket_id=storage.objects.bucket_id
      and m.object_key=storage.objects.name and m.owner_id=(select auth.uid())
      and m.visibility='private' and m.status='pending')
);
create policy shared_select on storage.objects for select to authenticated using (
  bucket_id='duodle-shared' and exists(select 1 from public.media_objects m
    where m.bucket_id=storage.objects.bucket_id and m.object_key=storage.objects.name
      and m.visibility='shared' and m.status='ready' and duodle_private.is_active_member(m.couple_id))
);
create policy shared_insert on storage.objects for insert to authenticated with check (
  bucket_id='duodle-shared' and (storage.foldername(name))[2]=(select auth.uid())::text
  and exists(select 1 from public.media_objects m where m.bucket_id=storage.objects.bucket_id
      and m.object_key=storage.objects.name and m.owner_id=(select auth.uid())
      and m.visibility='shared' and m.status='pending' and duodle_private.is_active_member(m.couple_id))
);
-- No client UPDATE/DELETE: upload with upsert=false, remove via trusted API.

-- Reserve using a client-generated UUID, reused for retries. Each pending/failed
-- reservation is charged at the maximum object size (2 MiB) until verified or
-- removed by a trusted cleanup process. Cap is 800,000,000 bytes across both buckets.
-- Assume only this API writes these buckets, no orphan/direct admin uploads.
create function public.reserve_media(
  p_media_id uuid, p_visibility text, p_purpose text, p_byte_size bigint,
  p_encryption_metadata jsonb, p_couple_id uuid default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); b text; k text; folder text; s text; used_bytes numeric; existing public.media_objects%rowtype;
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  if p_media_id is null or p_visibility is null or p_visibility not in ('private','shared')
    or p_purpose is null or p_purpose not in ('memory','thumbnail','doodle','avatar')
    or p_byte_size is null or p_byte_size not between 1 and 2097152
    or jsonb_typeof(p_encryption_metadata) is distinct from 'object'
    or octet_length(p_encryption_metadata::text)>16384 then
    return jsonb_build_object('ok',false,'error','INVALID_MEDIA'); end if;
  if (p_visibility='private' and (p_couple_id is not null or p_purpose not in ('avatar','doodle')))
    or (p_visibility='shared' and (p_couple_id is null or p_purpose not in ('memory','thumbnail','doodle'))) then
    return jsonb_build_object('ok',false,'error','INVALID_SCOPE'); end if;
  -- Global quota serialization (sufficient for a single couple).
  perform pg_advisory_xact_lock(712603,2);
  if p_visibility='shared' then
    select status into s from public.couples where id=p_couple_id for update;
    if s is distinct from 'active' or not duodle_private.is_active_member(p_couple_id) then
      return jsonb_build_object('ok',false,'error','ROOM_UNAVAILABLE'); end if;
  end if;
  folder:=case p_purpose when 'memory' then 'memories' when 'thumbnail' then 'thumbnails' when 'doodle' then 'doodles' else 'avatars' end;
  if p_visibility='private' then b:='duodle-personal'; k:=u::text||'/'||folder||'/'||p_media_id::text||'.bin';
  else b:='duodle-shared'; k:=p_couple_id::text||'/'||u::text||'/'||folder||'/'||p_media_id::text||'.bin'; end if;
  select * into existing from public.media_objects where id=p_media_id;
  if found then
    if existing.owner_id<>u or existing.bucket_id<>b or existing.object_key<>k
       or existing.byte_size<>p_byte_size or existing.encryption_metadata<>p_encryption_metadata or existing.status='failed' then
      return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
    return jsonb_build_object('ok',true,'media_id',existing.id,'bucket_id',b,'object_key',k,'status',existing.status);
  end if;
  select coalesce(sum(case when status='ready' then byte_size else 2097152 end),0) into used_bytes from public.media_objects;
  if used_bytes+2097152>800000000 then return jsonb_build_object('ok',false,'error','STORAGE_QUOTA_EXCEEDED'); end if;
  insert into public.media_objects(id,owner_id,couple_id,visibility,bucket_id,object_key,purpose,byte_size,encryption_metadata)
    values(p_media_id,u,p_couple_id,p_visibility,b,k,p_purpose,p_byte_size,p_encryption_metadata);
  return jsonb_build_object('ok',true,'media_id',p_media_id,'bucket_id',b,'object_key',k,'status','pending');
end $$;

-- Read actual size from server-managed Storage metadata, never from Flutter.
-- A size mismatch leaves the record pending and inaccessible for download.
-- This verifies existence/size, NOT cryptographic authenticity (client AEAD).
create function public.finalize_media(p_media_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); m public.media_objects%rowtype; actual text; s text;
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform pg_advisory_xact_lock(712603,2);
  select * into m from public.media_objects where id=p_media_id and owner_id=u for update;
  if not found then return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
  if m.visibility='shared' then
    select status into s from public.couples where id=m.couple_id for update;
    if s is distinct from 'active' or not duodle_private.is_active_member(m.couple_id) then
      return jsonb_build_object('ok',false,'error','ROOM_UNAVAILABLE'); end if;
  end if;
  if m.status not in ('pending','ready') then return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
  select o.metadata->>'size' into actual from storage.objects o where o.bucket_id=m.bucket_id and o.name=m.object_key;
  if not found then return jsonb_build_object('ok',false,'error','OBJECT_NOT_FOUND'); end if;
  if actual is null or actual !~ '^[0-9]{1,10}$' then return jsonb_build_object('ok',false,'error','OBJECT_SIZE_UNAVAILABLE'); end if;
  if actual::bigint<>m.byte_size then return jsonb_build_object('ok',false,'error','SIZE_MISMATCH'); end if;
  update public.media_objects set status='ready' where id=m.id;
  return jsonb_build_object('ok',true,'media_id',m.id,'bucket_id',m.bucket_id,'object_key',m.object_key,'status','ready');
end $$;

revoke all on function public.reserve_media(uuid,text,text,bigint,jsonb,uuid), public.finalize_media(uuid) from public, anon, authenticated;
grant execute on function public.reserve_media(uuid,text,text,bigint,jsonb,uuid), public.finalize_media(uuid) to authenticated;
commit;
