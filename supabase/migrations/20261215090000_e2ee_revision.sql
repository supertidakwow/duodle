-- Prerequisite for the B2 gateway on a fresh Duodle media database.
begin;
select pg_advisory_xact_lock(712603,3);
select pg_advisory_xact_lock(712603,2);
do $$ begin
  if exists(select from public.media_objects) or exists(select from storage.objects
    where bucket_id in ('duodle-shared','duodle-personal','duodle-media')) then
    raise exception 'Migrate existing media before switching buckets';
  end if;
end $$;

alter table public.media_objects
  drop constraint media_objects_bucket_id_check,
  drop constraint media_objects_check,
  add constraint media_single_bucket check (
    bucket_id='duodle-media' and object_key=owner_id::text||'/'||id::text||'.enc'
    and ((visibility='private' and couple_id is null) or (visibility='shared' and couple_id is not null))),
  add column payload_generation integer not null default 1 check(payload_generation>0);

create table public.media_key_envelopes (
  media_id uuid references public.media_objects(id) on delete cascade,
  payload_generation integer not null,
  recipient_id uuid references auth.users(id) on delete cascade,
  envelope bytea not null check(octet_length(envelope)=1229
    and substring(envelope from 1 for 5)=decode('4b50474501','hex')),
  primary key(media_id,payload_generation,recipient_id)
);
create table public.media_access_grants (
  media_id uuid references public.media_objects(id) on delete cascade,
  granted_to uuid not null,
  pairing_id uuid not null,
  foreign key(pairing_id,granted_to) references public.couple_members(couple_id,user_id) on delete cascade,
  primary key(media_id,granted_to)
);
alter table public.media_key_envelopes enable row level security;
alter table public.media_access_grants enable row level security;
revoke all on public.media_key_envelopes, public.media_access_grants from public,anon,authenticated;

create function duodle_private.can_read_media(p_media_id uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select duodle_private.account_available() and exists (
    select 1 from public.media_objects m
    where m.id=p_media_id and m.status='ready'
    and not exists(select from duodle_private.media_deletions where media_id=m.id)
    and (m.owner_id=auth.uid() or (m.visibility='shared'
      and duodle_private.is_active_member(m.couple_id)
      and exists(select from public.media_access_grants g where g.media_id=m.id
        and g.granted_to=auth.uid() and g.pairing_id=m.couple_id)))
  )
$$;
revoke all on function duodle_private.can_read_media(uuid) from public,anon;
grant execute on function duodle_private.can_read_media(uuid) to authenticated;
grant select on public.media_key_envelopes to authenticated;
create policy read_own_envelope on public.media_key_envelopes for select to authenticated
using(recipient_id=auth.uid() and duodle_private.can_read_media(media_id));
commit;
