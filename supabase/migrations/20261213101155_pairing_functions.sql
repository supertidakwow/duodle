-- Duodle: apply AFTER duodle_initial_schema.sql. No client membership writes.
begin;
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
do $$ begin
  if not exists (select 1 from pg_extension e join pg_namespace n on n.oid=e.extnamespace
      where e.extname='pgcrypto' and n.nspname='extensions') then
    raise exception 'pgcrypto is not in extensions schema; adapt qualified calls before deployment';
  end if;
end $$;

-- Secrets and rate counters are never exposed via PostgREST.
create table duodle_private.pairing_secret (
  singleton boolean primary key default true check (singleton),
  secret bytea not null check (octet_length(secret)=32)
);
insert into duodle_private.pairing_secret(secret) values (extensions.gen_random_bytes(32));
create table duodle_private.pairing_rate (
  user_id uuid not null references auth.users(id) on delete cascade,
  action text not null check (action in ('create','lookup')),
  window_start timestamptz not null,
  attempts integer not null check (attempts>0),
  primary key(user_id,action)
);
revoke all on duodle_private.pairing_secret, duodle_private.pairing_rate from public, anon, authenticated, service_role;

create function duodle_private.pairing_digest(p_code text) returns text
language sql stable security definer set search_path='' as $$
  select pg_catalog.encode(extensions.hmac(pg_catalog.convert_to(p_code,'UTF8'), s.secret,'sha256'),'hex')
  from duodle_private.pairing_secret s where s.singleton
$$;
revoke all on function duodle_private.pairing_digest(text) from public, anon, authenticated, service_role;

-- Fixed 15-minute window; invalid attempts return JSON (not SQL exceptions),
-- so their rate counter commits. Per-user limiter, not an IP/WAF limiter.
create function duodle_private.take_pairing_attempt(p_user uuid,p_action text,p_limit integer) returns boolean
language plpgsql security definer set search_path='' as $$
declare n integer; t timestamptz := clock_timestamp();
begin
  insert into duodle_private.pairing_rate as r(user_id,action,window_start,attempts)
  values(p_user,p_action,t,1)
  on conflict(user_id,action) do update set
    attempts=case when r.window_start <= t-interval '15 minutes' then 1 else least(r.attempts+1,1000000) end,
    window_start=case when r.window_start <= t-interval '15 minutes' then t else r.window_start end
  returning attempts into n;
  return n <= p_limit;
end $$;
revoke all on function duodle_private.take_pairing_attempt(uuid,text,integer) from public, anon, authenticated, service_role;

-- All pairing mutations serialized by one transaction advisory lock.
-- Deliberately simple for Duodle's two-user deployment. Room row locks also
-- serialize membership changes against media RPCs. Do not mutate membership
-- through another backend path without equivalent locking and invariants.
create function public.create_pairing_invite() returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); room uuid; room_status text; code text; digest text;
  iid uuid; expires timestamptz; b bytea; i integer; tries integer;
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  if not duodle_private.take_pairing_attempt(u,'create',5) then
    return jsonb_build_object('ok',false,'error','RATE_LIMITED'); end if;
  perform pg_advisory_xact_lock(712603,1);
  select c.id,c.status into room,room_status from public.couples c
    join public.couple_members m on m.couple_id=c.id
    where m.user_id=u and m.left_at is null for update of c;
  if room is not null and room_status <> 'pending' then
    return jsonb_build_object('ok',false,'error','ALREADY_PAIRED'); end if;
  if room is null then
    insert into public.couples default values returning id into room;
    insert into public.couple_members(couple_id,user_id,slot) values(room,u,1);
  end if;
  -- Regenerate invalidates the previous code; plaintext is returned only once.
  -- Generate first, then revoke old invite on successful insertion.
  for tries in 1..20 loop
    b := extensions.gen_random_bytes(6); code := '';
    for i in 0..5 loop code := code || substr(alphabet,1+(get_byte(b,i) & 31),1); end loop;
    digest := duodle_private.pairing_digest(code);
    insert into public.pairing_invites(couple_id,created_by,code_digest,created_at,expires_at)
      values(room,u,digest,clock_timestamp(),clock_timestamp()+interval '15 minutes')
      on conflict(code_digest) do nothing returning id,expires_at into iid,expires;
    if iid is not null then exit; end if;
  end loop;
  if iid is null then raise exception 'Invite generation failed; retry'; end if;
  update public.pairing_invites set revoked_at=clock_timestamp()
    where couple_id=room and id<>iid and consumed_at is null and revoked_at is null;
  return jsonb_build_object('ok',true,'couple_id',room,'invite_id',iid,'code',code,'expires_at',expires);
end $$;

create function public.preview_pairing_invite(p_code text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); code text := upper(btrim(coalesce(p_code,''))); inv public.pairing_invites%rowtype; display text;
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  if not duodle_private.take_pairing_attempt(u,'lookup',10) then return jsonb_build_object('ok',false,'error','RATE_LIMITED'); end if;
  if code !~ '^[A-HJ-NP-Z2-9]{6}$' then return jsonb_build_object('ok',false,'error','INVITE_UNAVAILABLE'); end if;
  if exists(select 1 from public.couple_members where user_id=u and left_at is null) then
    return jsonb_build_object('ok',false,'error','LEAVE_CURRENT_ROOM_FIRST'); end if;
  select i.* into inv from public.pairing_invites i join public.couples c on c.id=i.couple_id
    join public.couple_members m on m.couple_id=i.couple_id and m.user_id=i.created_by
    where i.code_digest=duodle_private.pairing_digest(code) and i.created_by<>u
      and i.consumed_at is null and i.revoked_at is null and i.expires_at>clock_timestamp()
      and c.status='pending' and m.slot=1 and m.left_at is null;
  if not found then return jsonb_build_object('ok',false,'error','INVITE_UNAVAILABLE'); end if;
  select p.display_name into display from public.profiles p where p.user_id=inv.created_by;
  return jsonb_build_object('ok',true,'invite_id',inv.id,'inviter_name',coalesce(display,'Pengguna Duodle'),'expires_at',inv.expires_at);
end $$;

-- Pass the previewed invite ID as well, preventing a confirmation of another invite.
create function public.accept_pairing_invite(p_code text,p_invite_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); code text := upper(btrim(coalesce(p_code,''))); inv public.pairing_invites%rowtype; s text;
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  if not duodle_private.take_pairing_attempt(u,'lookup',10) then return jsonb_build_object('ok',false,'error','RATE_LIMITED'); end if;
  if p_invite_id is null or code !~ '^[A-HJ-NP-Z2-9]{6}$' then return jsonb_build_object('ok',false,'error','INVITE_UNAVAILABLE'); end if;
  perform pg_advisory_xact_lock(712603,1);
  if exists(select 1 from public.couple_members where user_id=u and left_at is null) then
    return jsonb_build_object('ok',false,'error','LEAVE_CURRENT_ROOM_FIRST'); end if;
  select i.* into inv from public.pairing_invites i where i.id=p_invite_id and i.code_digest=duodle_private.pairing_digest(code)
      and i.created_by<>u and i.consumed_at is null and i.revoked_at is null and i.expires_at>clock_timestamp();
  if not found then return jsonb_build_object('ok',false,'error','INVITE_UNAVAILABLE'); end if;
  select status into s from public.couples where id=inv.couple_id for update;
  if s is distinct from 'pending' or inv.expires_at<=clock_timestamp()
    or not exists(select 1 from public.couple_members where couple_id=inv.couple_id and user_id=inv.created_by and slot=1 and left_at is null)
    or (select count(*) from public.couple_members where couple_id=inv.couple_id)<>1 then
    return jsonb_build_object('ok',false,'error','INVITE_UNAVAILABLE'); end if;
  insert into public.couple_members(couple_id,user_id,slot) values(inv.couple_id,u,2);
  update public.couples set status='active' where id=inv.couple_id;
  update public.pairing_invites set consumed_at=clock_timestamp() where id=inv.id;
  update public.pairing_invites set revoked_at=clock_timestamp() where couple_id=inv.couple_id and id<>inv.id and consumed_at is null and revoked_at is null;
  return jsonb_build_object('ok',true,'couple_id',inv.couple_id,'status','active');
end $$;

-- Explicit room ID protects against stale screens cancelling a newer room.
create function public.cancel_pairing_invite(p_couple_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); s text; t timestamptz;
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform pg_advisory_xact_lock(712603,1);
  select c.status into s from public.couples c join public.couple_members m on m.couple_id=c.id
    where c.id=p_couple_id and m.user_id=u and m.slot=1 and m.left_at is null for update of c;
  if s is distinct from 'pending' then return jsonb_build_object('ok',false,'error','ROOM_UNAVAILABLE'); end if;
  t:=clock_timestamp();
  update public.pairing_invites set revoked_at=t where couple_id=p_couple_id and consumed_at is null and revoked_at is null;
  update public.couple_members set left_at=t where couple_id=p_couple_id and left_at is null;
  update public.couples set status='ended',ended_at=t where id=p_couple_id;
  return jsonb_build_object('ok',true,'couple_id',p_couple_id,'status','ended');
end $$;

-- Keeps historical membership rows for content FKs, but RLS revokes room access.
create function public.unpair(p_couple_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid := auth.uid(); s text; t timestamptz;
begin
  if u is null then return jsonb_build_object('ok',false,'error','UNAUTHENTICATED'); end if;
  perform pg_advisory_xact_lock(712603,1);
  select c.status into s from public.couples c join public.couple_members m on m.couple_id=c.id
    where c.id=p_couple_id and m.user_id=u and m.left_at is null for update of c;
  if s is distinct from 'active' then return jsonb_build_object('ok',false,'error','ROOM_UNAVAILABLE'); end if;
  t:=clock_timestamp();
  update public.pairing_invites set revoked_at=t where couple_id=p_couple_id and consumed_at is null and revoked_at is null;
  update public.couple_members set left_at=t where couple_id=p_couple_id and left_at is null;
  update public.couples set status='ended',ended_at=t where id=p_couple_id;
  return jsonb_build_object('ok',true,'couple_id',p_couple_id,'status','ended');
end $$;

revoke all on function public.create_pairing_invite(), public.preview_pairing_invite(text), public.accept_pairing_invite(text,uuid), public.cancel_pairing_invite(uuid), public.unpair(uuid) from public, anon, authenticated;
grant execute on function public.create_pairing_invite(), public.preview_pairing_invite(text), public.accept_pairing_invite(text,uuid), public.cancel_pairing_invite(uuid), public.unpair(uuid) to authenticated;
commit;
