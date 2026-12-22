begin;
create table duodle_private.account_deletions (
 user_id uuid primary key references auth.users(id) on delete cascade,
 started_at timestamptz not null default now()
);
create table duodle_private.media_deletions (
 media_id uuid primary key,
 owner_id uuid not null references auth.users(id) on delete cascade,
 started_at timestamptz not null default now()
);
revoke all on duodle_private.account_deletions, duodle_private.media_deletions from public, anon, authenticated, service_role;

create function duodle_private.account_available() returns boolean
language sql stable security definer set search_path='' as $duodle_block_1$
 select auth.uid() is not null
 and exists(select 1 from auth.users where id=auth.uid())
 and not exists(select 1 from duodle_private.account_deletions where user_id=auth.uid());
$duodle_block_1$;
revoke all on function duodle_private.account_available() from public, anon, authenticated;
grant execute on function duodle_private.account_available() to authenticated;

do $duodle_block_2$ declare t text; begin
 foreach t in array array['profiles','couples','couple_members','pairing_invites','moods','letters','memories','memory_media','media_objects','doodles','calendar_events','bucket_items','device_tokens','device_keys','encrypted_key_backups','notification_preferences'] loop
  execute format('create policy account_not_deleting on public.%I as restrictive for all to authenticated using ((select duodle_private.account_available())) with check ((select duodle_private.account_available()))',t);
 end loop;
end;
$duodle_block_2$;
create policy duodle_account_not_deleting on storage.objects as restrictive for all to authenticated
 using (bucket_id not in ('duodle-personal','duodle-shared') or (select duodle_private.account_available()))
 with check (bucket_id not in ('duodle-personal','duodle-shared') or (select duodle_private.account_available()));

create function duodle_private.can_upload_during_deletion(p_bucket text,p_key text) returns boolean
language plpgsql volatile security definer set search_path='' as $duodle_block_3$
declare m public.media_objects%rowtype;
begin
 if p_bucket not in ('duodle-personal','duodle-shared') then return true; end if;
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return false; end if;
 select * into m from public.media_objects where bucket_id=p_bucket and object_key=p_key and owner_id=auth.uid() for update;
 return found and m.status='pending' and (m.visibility='private' or duodle_private.is_active_member(m.couple_id));
end;
$duodle_block_3$;
revoke all on function duodle_private.can_upload_during_deletion(text,text) from public, anon, authenticated;
grant execute on function duodle_private.can_upload_during_deletion(text,text) to authenticated;
create policy duodle_upload_delete_guard on storage.objects as restrictive for insert to authenticated
 with check (duodle_private.can_upload_during_deletion(bucket_id,name));

alter function public.create_pairing_invite() set schema duodle_private;
revoke all on function duodle_private.create_pairing_invite() from public, anon, authenticated, service_role;
create function public.create_pairing_invite() returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_4$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return duodle_private.create_pairing_invite();
end;
$duodle_block_4$;
revoke all on function public.create_pairing_invite() from public, anon, authenticated;
grant execute on function public.create_pairing_invite() to authenticated;

alter function public.preview_pairing_invite(text) set schema duodle_private;
revoke all on function duodle_private.preview_pairing_invite(text) from public, anon, authenticated, service_role;
create function public.preview_pairing_invite(p_code text) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_5$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return duodle_private.preview_pairing_invite(p_code);
end;
$duodle_block_5$;
revoke all on function public.preview_pairing_invite(text) from public, anon, authenticated;
grant execute on function public.preview_pairing_invite(text) to authenticated;

alter function public.accept_pairing_invite(text,uuid) set schema duodle_private;
revoke all on function duodle_private.accept_pairing_invite(text,uuid) from public, anon, authenticated, service_role;
create function public.accept_pairing_invite(p_code text,p_invite_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_6$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return duodle_private.accept_pairing_invite(p_code,p_invite_id);
end;
$duodle_block_6$;
revoke all on function public.accept_pairing_invite(text,uuid) from public, anon, authenticated;
grant execute on function public.accept_pairing_invite(text,uuid) to authenticated;

alter function public.cancel_pairing_invite(uuid) set schema duodle_private;
revoke all on function duodle_private.cancel_pairing_invite(uuid) from public, anon, authenticated, service_role;
create function public.cancel_pairing_invite(p_couple_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_7$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return duodle_private.cancel_pairing_invite(p_couple_id);
end;
$duodle_block_7$;
revoke all on function public.cancel_pairing_invite(uuid) from public, anon, authenticated;
grant execute on function public.cancel_pairing_invite(uuid) to authenticated;

alter function public.unpair(uuid) set schema duodle_private;
revoke all on function duodle_private.unpair(uuid) from public, anon, authenticated, service_role;
create function public.unpair(p_couple_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_8$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return duodle_private.unpair(p_couple_id);
end;
$duodle_block_8$;
revoke all on function public.unpair(uuid) from public, anon, authenticated;
grant execute on function public.unpair(uuid) to authenticated;

alter function public.reserve_media(uuid,text,text,bigint,jsonb,uuid) set schema duodle_private;
revoke all on function duodle_private.reserve_media(uuid,text,text,bigint,jsonb,uuid) from public, anon, authenticated, service_role;
create function public.reserve_media(p_media_id uuid,p_visibility text,p_purpose text,p_byte_size bigint,p_encryption_metadata jsonb,p_couple_id uuid default null) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_9$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 if exists(select 1 from duodle_private.media_deletions where media_id=p_media_id) then return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
 return duodle_private.reserve_media(p_media_id,p_visibility,p_purpose,p_byte_size,p_encryption_metadata,p_couple_id);
end;
$duodle_block_9$;
revoke all on function public.reserve_media(uuid,text,text,bigint,jsonb,uuid) from public, anon, authenticated;
grant execute on function public.reserve_media(uuid,text,text,bigint,jsonb,uuid) to authenticated;

alter function public.finalize_media(uuid) set schema duodle_private;
revoke all on function duodle_private.finalize_media(uuid) from public, anon, authenticated, service_role;
create function public.finalize_media(p_media_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_10$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return duodle_private.finalize_media(p_media_id);
end;
$duodle_block_10$;
revoke all on function public.finalize_media(uuid) from public, anon, authenticated;
grant execute on function public.finalize_media(uuid) to authenticated;

alter function public.set_bucket_item_completed(uuid,boolean) set schema duodle_private;
revoke all on function duodle_private.set_bucket_item_completed(uuid,boolean) from public, anon, authenticated, service_role;
create function public.set_bucket_item_completed(p_item_id uuid,p_completed boolean) returns boolean
language plpgsql security definer set search_path='' as $duodle_block_11$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not duodle_private.account_available() then raise exception 'Account unavailable'; end if;
 return duodle_private.set_bucket_item_completed(p_item_id,p_completed);
end;
$duodle_block_11$;
revoke all on function public.set_bucket_item_completed(uuid,boolean) from public, anon, authenticated;
grant execute on function public.set_bucket_item_completed(uuid,boolean) to authenticated;

create function public.begin_media_deletion(p_user_id uuid,p_media_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_12$
declare m public.media_objects%rowtype;
begin
 perform pg_advisory_xact_lock(712603,3);
 if not exists(select 1 from auth.users where id=p_user_id) then return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 select * into m from public.media_objects where id=p_media_id and owner_id=p_user_id for update;
 if not found then
  if exists (
    select 1 from duodle_private.media_deletions
    where media_id = p_media_id and owner_id = p_user_id
  ) then
    return jsonb_build_object('ok', true, 'already_deleted', true);
  end if;
  return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE');
 end if;
 if m.status='pending' then return jsonb_build_object('ok',false,'error','UPLOAD_PENDING'); end if;
 insert into duodle_private.media_deletions(media_id,owner_id) values(m.id,p_user_id) on conflict do nothing;
 update public.media_objects set status='failed' where id=m.id;
 return jsonb_build_object('ok',true,'media_id',m.id,'bucket_id',m.bucket_id,'object_key',m.object_key);
end;
$duodle_block_12$;

create function public.finish_media_deletion(p_user_id uuid,p_media_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_13$
declare m public.media_objects%rowtype;
begin
 perform pg_advisory_xact_lock(712603,3);
 if not exists(select 1 from duodle_private.media_deletions where media_id=p_media_id and owner_id=p_user_id) then
  return jsonb_build_object('ok',false,'error','MEDIA_UNAVAILABLE'); end if;
 select * into m from public.media_objects where id=p_media_id and owner_id=p_user_id for update;
 if not found then return jsonb_build_object('ok',true,'already_deleted',true); end if;
 if m.status<>'failed' or exists(select 1 from storage.objects o where o.bucket_id=m.bucket_id and o.name=m.object_key) then
  return jsonb_build_object('ok',false,'error','OBJECT_STILL_PRESENT'); end if;
 update public.profiles set avatar_object_key=null where user_id=p_user_id and avatar_object_key=m.object_key;
 delete from public.media_objects where id=m.id and owner_id=p_user_id;
 return jsonb_build_object('ok',true,'media_id',p_media_id);
end;
$duodle_block_13$;

create function public.begin_account_deletion(p_user_id uuid,p_session_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_14$
declare t timestamptz:=clock_timestamp(); room uuid;
begin
 perform pg_advisory_xact_lock(712603,3);
 if not exists(select 1 from auth.sessions s where s.id=p_session_id and s.user_id=p_user_id
      and s.created_at>=t-interval '10 minutes') then
  return jsonb_build_object('ok',false,'error','REAUTH_REQUIRED'); end if;
 insert into duodle_private.account_deletions(user_id) values(p_user_id) on conflict do nothing;
 for room in select c.id from public.couples c join public.couple_members m on m.couple_id=c.id
    where m.user_id=p_user_id and m.left_at is null and c.status in ('pending','active') for update of c loop
  update public.pairing_invites set revoked_at=t where couple_id=room and consumed_at is null and revoked_at is null;
  update public.couple_members set left_at=t where couple_id=room and left_at is null;
  update public.couples set status='ended',ended_at=t where id=room;
 end loop;
 delete from public.device_tokens where user_id=p_user_id;
 insert into duodle_private.media_deletions(media_id,owner_id)
   select id,owner_id from public.media_objects where owner_id=p_user_id on conflict do nothing;
 update public.media_objects set status='failed' where owner_id=p_user_id;
 return jsonb_build_object('ok',true);
end;
$duodle_block_14$;

create function public.account_deletion_batch(p_user_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_15$
begin
 if not exists(select 1 from duodle_private.account_deletions where user_id=p_user_id) then
   return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 return jsonb_build_object('ok',true,'items',coalesce((select jsonb_agg(to_jsonb(x)) from
   (select id as media_id,bucket_id,object_key from public.media_objects where owner_id=p_user_id order by id limit 20) x),'[]'::jsonb));
end;
$duodle_block_15$;

create function public.check_account_deletion(p_user_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $duodle_block_16$
begin
 perform pg_advisory_xact_lock(712603,3);
 if not exists(select 1 from duodle_private.account_deletions where user_id=p_user_id) then
  return jsonb_build_object('ok',false,'error','ACCOUNT_UNAVAILABLE'); end if;
 if exists(select 1 from public.media_objects where owner_id=p_user_id) then
  return jsonb_build_object('ok',false,'error','MEDIA_REMAINING'); end if;
 if exists(select 1 from storage.objects o where
     to_jsonb(o)->>'owner_id'=p_user_id::text or to_jsonb(o)->>'owner'=p_user_id::text
     or (o.bucket_id='duodle-personal' and split_part(o.name,'/',1)=p_user_id::text)
     or (o.bucket_id='duodle-shared' and split_part(o.name,'/',2)=p_user_id::text)) then
   return jsonb_build_object('ok',false,'error','UNTRACKED_STORAGE_OBJECTS'); end if;
 return jsonb_build_object('ok',true);
end;
$duodle_block_16$;

revoke all on function public.begin_media_deletion(uuid,uuid),public.finish_media_deletion(uuid,uuid),public.begin_account_deletion(uuid,uuid),public.account_deletion_batch(uuid),public.check_account_deletion(uuid) from public,anon,authenticated;
grant execute on function public.begin_media_deletion(uuid,uuid),public.finish_media_deletion(uuid,uuid),public.begin_account_deletion(uuid,uuid),public.account_deletion_batch(uuid),public.check_account_deletion(uuid) to service_role;
commit;
