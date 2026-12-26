-- Opt-in real-time location sharing (F18 / BR-07 / FR-33).
-- Stores only the latest coordinate per (couple_id, user_id); no location history.
begin;

create table public.live_locations (
  couple_id uuid not null,
  user_id uuid not null default auth.uid(),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  accuracy_meters real check (accuracy_meters is null or accuracy_meters >= 0),
  heading real check (heading is null or (heading >= 0 and heading <= 360)),
  speed_mps real check (speed_mps is null or speed_mps >= 0),
  is_sharing boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (couple_id, user_id),
  foreign key (couple_id, user_id) references public.couple_members(couple_id, user_id) on delete cascade
);

alter table public.live_locations replica identity full;
alter table public.live_locations enable row level security;

revoke all privileges on table public.live_locations from public, anon, authenticated;
grant all privileges on table public.live_locations to service_role;
grant select, insert, delete on table public.live_locations to authenticated;
grant update(couple_id, user_id, latitude, longitude, accuracy_meters, heading, speed_mps, is_sharing, updated_at) on table public.live_locations to authenticated;

create policy account_not_deleting on public.live_locations as restrictive for all to authenticated
  using ((select duodle_private.account_available()))
  with check ((select duodle_private.account_available()));

create policy live_locations_read on public.live_locations for select to authenticated
  using (duodle_private.is_active_member(couple_id) and (user_id = (select auth.uid()) or is_sharing));

create policy live_locations_insert_own on public.live_locations for insert to authenticated
  with check (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id));

create policy live_locations_update_own on public.live_locations for update to authenticated
  using (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id))
  with check (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id));

create policy live_locations_delete_own on public.live_locations for delete to authenticated
  using (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id));

create trigger duodle_touch_updated_at
  before insert or update on public.live_locations
  for each row execute function duodle_private.touch_updated_at();

create function duodle_private.purge_live_locations() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.live_locations where couple_id = new.id;
  return new;
end $$;
revoke all on function duodle_private.purge_live_locations() from public;

create trigger duodle_purge_live_locations_on_couple_end
  after update of status on public.couples
  for each row
  when (new.status = 'ended' and old.status is distinct from 'ended')
  execute function duodle_private.purge_live_locations();

-- PGlite test runs do not pre-create the supabase_realtime publication.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'live_locations'
    ) then
      alter publication supabase_realtime add table public.live_locations;
    end if;
  end if;
end $$;

commit;
