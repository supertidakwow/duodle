-- KripPGC v1 uses a room-scoped identity, separate from device signing keys.
create table public.room_public_keys (
  couple_id uuid not null,
  user_id uuid not null default auth.uid(),
  public_key text not null check (length(public_key) = 1628
    and octet_length(decode(public_key,'base64')) = 1221
    and substring(decode(public_key,'base64') from 1 for 5) = decode('4b50475001','hex')),
  primary key (couple_id,user_id),
  foreign key (couple_id,user_id) references public.couple_members(couple_id,user_id) on delete cascade
);
create table public.room_identity_backups (
  couple_id uuid not null,
  user_id uuid not null default auth.uid(),
  encrypted_backup text not null check (length(encrypted_backup) = 124
    and octet_length(decode(encrypted_backup,'base64')) = 93
    and substring(decode(encrypted_backup,'base64') from 1 for 5) = decode('4b50475201','hex')),
  primary key (couple_id,user_id),
  foreign key (couple_id,user_id) references public.room_public_keys(couple_id,user_id) on delete cascade
);

alter table public.room_public_keys enable row level security;
alter table public.room_identity_backups enable row level security;
revoke all on public.room_public_keys, public.room_identity_backups from public, anon, authenticated;
grant select, insert on public.room_public_keys, public.room_identity_backups to authenticated;

create policy room_key_read on public.room_public_keys for select to authenticated
using (duodle_private.is_active_member(couple_id));
create policy room_key_register on public.room_public_keys for insert to authenticated
with check (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id));
create policy room_backup_owner on public.room_identity_backups for all to authenticated
using (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id))
with check (user_id = (select auth.uid()) and duodle_private.is_active_member(couple_id));
